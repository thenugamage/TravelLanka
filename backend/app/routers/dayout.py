import logging
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.models.active_dayout_session import ActiveDayOutSession
from app.models.user import User
from app.routers.auth import get_current_active_user
from app.schemas.active_dayout import ActiveDayOutUpsertRequest, ActiveDayOutResponse
from app.schemas.dayout import (
    DayOutChatRequest,
    DayOutChatResponse,
    DayOutPlan,
    DayOutProfile,
)
from app.services.dayout_service import generate_dayout_plan
from app.services.llm_prompt_parser import extract_dayout_profile, extract_dayout_modification_intent

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/dayout", tags=["Day Out"])


@router.post("/generate", response_model=DayOutPlan)
def generate_direct(profile: DayOutProfile, db: Session = Depends(get_db)):
    """
    Direct plan generation from a complete DayOutProfile.
    Used by the Day Out onboarding screen after the questionnaire is complete.
    """
    plan = generate_dayout_plan(db, profile)
    if not plan:
        raise HTTPException(status_code=422, detail="Could not generate a day out plan.")
    return plan


@router.post("/chat", response_model=DayOutChatResponse)
def dayout_chat(req: DayOutChatRequest, db: Session = Depends(get_db)):
    history_dicts = [{"role": m.role, "content": m.content} for m in req.history]
    curr_profile_dict = req.profile.model_dump() if req.profile else {}

    # ── Survey phase (no plan yet) ────────────────────────────────────────────
    if not req.current_plan:
        try:
            extraction = extract_dayout_profile(history_dicts, curr_profile_dict)
            profile = DayOutProfile(**extraction.profile.model_dump())

            if not extraction.is_complete:
                return DayOutChatResponse(
                    reply=extraction.ai_reply,
                    plan=None,
                    profile=profile,
                    is_complete=False,
                )

            plan = generate_dayout_plan(db, profile)
            if not plan:
                return DayOutChatResponse(
                    reply=(
                        "I couldn't build your day plan right now — "
                        "try describing what you'd like to do differently."
                    ),
                    plan=None,
                    profile=profile,
                    is_complete=False,
                )

            return DayOutChatResponse(
                reply=extraction.ai_reply,
                plan=plan,
                profile=profile,
                is_complete=True,
            )

        except RuntimeError as e:
            logger.error("Day Out extraction error: %s", e)
            return DayOutChatResponse(
                reply="I hit a snag — could you describe what you're looking for in your own words?",
                plan=None,
                profile=DayOutProfile(**curr_profile_dict) if curr_profile_dict else None,
                is_complete=False,
            )
        except Exception:
            logger.exception("Unexpected Day Out chat error")
            return DayOutChatResponse(
                reply="Something went wrong. Please try again.",
                plan=None,
                profile=None,
                is_complete=False,
            )

    # ── Modification phase (plan exists, user wants changes) ──────────────────
    try:
        # Detect intent before deciding whether to regenerate
        intent = extract_dayout_modification_intent(req.message, history_dicts)

        if not intent.needs_replan:
            # User is asking a question — reply without touching the plan
            return DayOutChatResponse(
                reply=intent.reply,
                plan=None,
                profile=req.profile,
                is_complete=True,
            )

        # User wants a change — re-extract updated profile then regenerate
        extraction = extract_dayout_profile(history_dicts, curr_profile_dict)
        profile = DayOutProfile(**extraction.profile.model_dump())

        plan = generate_dayout_plan(db, profile)
        if not plan:
            return DayOutChatResponse(
                reply="Couldn't regenerate the plan. Try describing the change differently?",
                plan=None,
                profile=profile,
                is_complete=True,
            )

        return DayOutChatResponse(
            reply=intent.reply,
            plan=plan,
            profile=profile,
            is_complete=True,
        )

    except Exception:
        logger.exception("Day Out modification error")
        return DayOutChatResponse(
            reply="I couldn't update the plan. Please try again.",
            plan=None,
            profile=req.profile,
            is_complete=True,
        )


# ── Active day out session ────────────────────────────────────────────────────

@router.put("/active", response_model=ActiveDayOutResponse)
def upsert_active_dayout(
    req: ActiveDayOutUpsertRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user),
):
    """Create or overwrite the authenticated user's in-progress day out session."""
    session = db.query(ActiveDayOutSession).filter_by(user_id=current_user.id).first()
    now = datetime.now(timezone.utc)
    if session:
        session.plan = req.plan
        session.profile = req.profile
        session.chat_history = req.chat_history
        session.updated_at = now
    else:
        session = ActiveDayOutSession(
            user_id=current_user.id,
            plan=req.plan,
            profile=req.profile,
            chat_history=req.chat_history,
            updated_at=now,
        )
        db.add(session)
    db.commit()
    db.refresh(session)
    return ActiveDayOutResponse(
        id=session.id,
        plan=session.plan,
        profile=session.profile,
        chat_history=session.chat_history,
        created_at=str(session.created_at),
        updated_at=str(session.updated_at),
    )


@router.get("/active", response_model=ActiveDayOutResponse)
def get_active_dayout(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user),
):
    """Return the authenticated user's active day out session, or 404 if none."""
    session = db.query(ActiveDayOutSession).filter_by(user_id=current_user.id).first()
    if not session:
        raise HTTPException(status_code=404, detail="No active day out session")
    return ActiveDayOutResponse(
        id=session.id,
        plan=session.plan,
        profile=session.profile,
        chat_history=session.chat_history,
        created_at=str(session.created_at),
        updated_at=str(session.updated_at),
    )


@router.delete("/active", status_code=204)
def clear_active_dayout(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user),
):
    """Delete the active day out session (user ended or reset)."""
    session = db.query(ActiveDayOutSession).filter_by(user_id=current_user.id).first()
    if session:
        db.delete(session)
        db.commit()
