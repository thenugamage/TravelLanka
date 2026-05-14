from datetime import datetime, timezone
from typing import Annotated, Optional

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from app.core.db import get_db
from app.models.user import User
from app.models.active_trip_session import ActiveTripSession
from app.routers.auth import get_current_active_user, get_optional_user
from app.schemas.active_trip import ActiveTripUpsertRequest, ActiveTripResponse

from app.schemas.itinerary import (
    GenerateItineraryRequest,
    GenerateItineraryTextRequest,
    RecalculateItineraryRequest,
    GenerateItineraryResponse,
    BudgetViolationError,
    RoutingError,
)
from app.schemas.itinerary_store import SavedItinerarySummary, SavedItineraryDetail, SaveCurrentItineraryRequest
from app.services.itinerary_service import generate_itinerary, recalculate_itinerary, parse_itinerary_text
from app.services.itinerary_store_service import save_itinerary, list_saved_itineraries, get_saved_itinerary
from app.services.llm_prompt_parser import generate_nearby_services, generate_place_description

router = APIRouter(prefix="/itinerary", tags=["Itinerary"])

CurrentUser = Annotated[User, Depends(get_current_active_user)]
OptionalUser = Annotated[Optional[User], Depends(get_optional_user)]


def _run_generation(db, recalc_req):
    try:
        return generate_itinerary(db, recalc_req)
    except (RoutingError, BudgetViolationError) as e:
        raise HTTPException(status_code=422, detail=str(e))


@router.post("/generate", response_model=GenerateItineraryResponse)
def generate(req: GenerateItineraryRequest, db: Session = Depends(get_db)):
    recalc_req = RecalculateItineraryRequest(
        **req.model_dump(),
        locked_destinations={},
        locked_hotels={}
    )
    return _run_generation(db, recalc_req)


@router.post("/recalculate", response_model=GenerateItineraryResponse)
def recalculate(req: RecalculateItineraryRequest, db: Session = Depends(get_db)):
    """The AI-powered adaptive endpoint. Resolves new constraints and provides feedback."""
    try:
        return recalculate_itinerary(db, req)
    except (RoutingError, BudgetViolationError) as e:
        raise HTTPException(status_code=422, detail=str(e))


@router.post("/generate-text", response_model=GenerateItineraryResponse)
def generate_text(req: GenerateItineraryTextRequest, db: Session = Depends(get_db)):
    parsed_dict = parse_itinerary_text(req.text)
    recalc_req = RecalculateItineraryRequest(
        days=parsed_dict["days"],
        budget_lkr=parsed_dict["budget_lkr"],
        group_size=parsed_dict["group_size"],
        interests=parsed_dict["interests"],
        start_location=parsed_dict["start_location"],
        locked_destinations={},
        locked_hotels={}
    )
    return _run_generation(db, recalc_req)


@router.post("/generate-save", response_model=SavedItineraryDetail)
def generate_and_save(req: GenerateItineraryRequest, db: Session = Depends(get_db), current_user: OptionalUser = None):
    recalc_req = RecalculateItineraryRequest(
        **req.model_dump(),
        locked_destinations={},
        locked_hotels={}
    )
    try:
        resp = generate_itinerary(db, recalc_req)
    except (RoutingError, BudgetViolationError) as e:
        raise HTTPException(status_code=422, detail=str(e))

    row = save_itinerary(
        db=db,
        days=req.days,
        budget_lkr=req.budget_lkr,
        group_size=req.group_size,
        interests=req.interests,
        start_location=req.start_location,
        total_cost_lkr=resp.total_cost_lkr,
        remaining_budget_lkr=resp.remaining_budget_lkr,
        cost_breakdown=resp.cost_breakdown.model_dump(),
        legs=[L.model_dump() for L in resp.legs],
        days_plan=[D.model_dump() for D in resp.days],
        notes=f"AI Feedback: {resp.feedback}",
        user_id=current_user.id if current_user else None,
    )

    return SavedItineraryDetail(
        id=row.id,
        created_at=row.created_at,
        days=row.days,
        budget_lkr=row.budget_lkr,
        group_size=row.group_size,
        interests=[i for i in (row.interests or "").split(",") if i],
        start_location=row.start_location,
        total_cost_lkr=row.total_cost_lkr,
        remaining_budget_lkr=row.remaining_budget_lkr,
        cost_breakdown=row.cost_breakdown,
        legs=row.legs,
        days_plan=row.days_plan,
        notes=row.notes,
    )


@router.post("/save-current", response_model=SavedItineraryDetail)
def save_current(req: SaveCurrentItineraryRequest, db: Session = Depends(get_db), current_user: OptionalUser = None):
    """Save the itinerary that was already generated in the chat session."""
    row = save_itinerary(
        db=db,
        days=req.days,
        budget_lkr=req.budget_lkr,
        group_size=req.group_size,
        interests=req.interests,
        start_location=req.start_location,
        total_cost_lkr=req.total_cost_lkr,
        remaining_budget_lkr=req.remaining_budget_lkr,
        cost_breakdown=req.cost_breakdown,
        legs=req.legs,
        days_plan=req.days_plan,
        notes=f"AI Feedback: {req.feedback}" if req.feedback else "",
        user_id=current_user.id if current_user else None,
    )
    return SavedItineraryDetail(
        id=row.id,
        created_at=row.created_at,
        days=row.days,
        budget_lkr=row.budget_lkr,
        group_size=row.group_size,
        interests=[i for i in (row.interests or "").split(",") if i],
        start_location=row.start_location,
        total_cost_lkr=row.total_cost_lkr,
        remaining_budget_lkr=row.remaining_budget_lkr,
        cost_breakdown=row.cost_breakdown,
        legs=row.legs,
        days_plan=row.days_plan,
        notes=row.notes,
    )


@router.get("/saved", response_model=list[SavedItinerarySummary])
def saved_list(db: Session = Depends(get_db), current_user: OptionalUser = None):
    rows = list_saved_itineraries(db, user_id=current_user.id if current_user else None)
    return [
        SavedItinerarySummary(
            id=r.id,
            created_at=r.created_at,
            days=r.days,
            start_location=r.start_location,
            total_cost_lkr=r.total_cost_lkr,
            remaining_budget_lkr=r.remaining_budget_lkr,
        )
        for r in rows
    ]


@router.get("/saved/{itinerary_id}", response_model=SavedItineraryDetail)
def saved_get(itinerary_id: int, db: Session = Depends(get_db), current_user: OptionalUser = None):
    r = get_saved_itinerary(db, itinerary_id, user_id=current_user.id if current_user else None)
    if not r:
        raise HTTPException(status_code=404, detail="Saved itinerary not found")

    return SavedItineraryDetail(
        id=r.id,
        created_at=r.created_at,
        days=r.days,
        budget_lkr=r.budget_lkr,
        group_size=r.group_size,
        interests=[i for i in (r.interests or "").split(",") if i],
        start_location=r.start_location,
        total_cost_lkr=r.total_cost_lkr,
        remaining_budget_lkr=r.remaining_budget_lkr,
        cost_breakdown=r.cost_breakdown,
        legs=r.legs,
        days_plan=r.days_plan,
        notes=r.notes,
    )


# ── Nearby services ───────────────────────────────────────────────────────────

@router.get("/nearby-services")
def nearby_services(destination: str):
    """Returns hospitals, police, pharmacies, supermarkets near a destination."""
    return generate_nearby_services(destination)


# ── Place intelligence ────────────────────────────────────────────────────────

@router.get("/place-info")
def place_info(destination: str, db: Session = Depends(get_db)):
    """Returns rich description, cultural info, best time, tips, and wiki link for a destination."""
    from app.models.destination import Destination as DestModel
    dest = db.query(DestModel).filter(DestModel.name.ilike(f"%{destination}%")).first()
    tags = dest.tags or "" if dest else ""
    region = dest.region or "Sri Lanka" if dest else "Sri Lanka"
    existing_desc = dest.description if dest else None

    info = generate_place_description(destination, tags, region)

    # Prefer real DB description over Gemini-generated one if it exists
    if existing_desc:
        info["description"] = existing_desc

    # Include photo_url and rating from DB if available
    if dest:
        info["photo_url"] = dest.photo_url
        info["rating"] = dest.rating

    return info


# ── Active trip session ───────────────────────────────────────────────────────

@router.put("/active", response_model=ActiveTripResponse)
def upsert_active_trip(
    req: ActiveTripUpsertRequest,
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user),
):
    """Create or overwrite the authenticated user's in-progress trip session."""
    session = db.query(ActiveTripSession).filter_by(user_id=current_user.id).first()
    now = datetime.now(timezone.utc)
    if session:
        session.itinerary = req.itinerary
        session.user_profile = req.user_profile
        session.chat_history = req.chat_history
        session.updated_at = now
    else:
        session = ActiveTripSession(
            user_id=current_user.id,
            itinerary=req.itinerary,
            user_profile=req.user_profile,
            chat_history=req.chat_history,
            updated_at=now,
        )
        db.add(session)
    db.commit()
    db.refresh(session)
    return ActiveTripResponse(
        id=session.id,
        itinerary=session.itinerary,
        user_profile=session.user_profile,
        chat_history=session.chat_history,
        created_at=str(session.created_at),
        updated_at=str(session.updated_at),
    )


@router.get("/active", response_model=ActiveTripResponse)
def get_active_trip(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user),
):
    """Return the authenticated user's active trip session, or 404 if none."""
    session = db.query(ActiveTripSession).filter_by(user_id=current_user.id).first()
    if not session:
        raise HTTPException(status_code=404, detail="No active trip session")
    return ActiveTripResponse(
        id=session.id,
        itinerary=session.itinerary,
        user_profile=session.user_profile,
        chat_history=session.chat_history,
        created_at=str(session.created_at),
        updated_at=str(session.updated_at),
    )


@router.delete("/active", status_code=204)
def clear_active_trip(
    db: Session = Depends(get_db),
    current_user: User = Depends(get_current_active_user),
):
    """Delete the active trip session (user marked trip as completed or reset)."""
    session = db.query(ActiveTripSession).filter_by(user_id=current_user.id).first()
    if session:
        db.delete(session)
        db.commit()