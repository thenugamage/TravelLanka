import json
import logging
from typing import Dict, List, Optional, Any

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.services.llm_prompt_parser import (
    extract_user_profile, parse_conversational_modification, explain_modification
)
from app.services.itinerary_service import recalculate_itinerary
from app.schemas.itinerary import (
    RecalculateItineraryRequest, GenerateItineraryResponse, UserProfile, BudgetViolationError, RoutingError
)

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/itinerary", tags=["Chat"])


class ChatMessage(BaseModel):
    role: str
    content: str


class ChatRequest(BaseModel):
    message: str
    history: List[ChatMessage] = Field(default_factory=list)
    current_itinerary: Optional[Dict[str, Any]] = None
    user_profile: Optional[UserProfile] = None


class ChatResponse(BaseModel):
    reply: str
    itinerary: Optional[GenerateItineraryResponse]
    user_profile: Optional[UserProfile]
    updated: bool


def _build_request_from_profile(p: UserProfile, overrides: Dict = None) -> RecalculateItineraryRequest:
    overrides = overrides or {}
    return RecalculateItineraryRequest(
        days=overrides.get("days", p.days),
        budget_lkr=overrides.get("budget_lkr", p.budget_lkr),
        group_size=overrides.get("group_size", p.group_size),
        start_location=overrides.get("start_location", p.start_location),
        end_location=overrides.get("end_location", p.end_location),
        interests=overrides.get("interests", p.travel_interests),
        transport_preferences=overrides.get("transport_preferences", p.transport_preferences),
        food_preferences=overrides.get("food_preferences", p.food_preferences),
        accommodation_type=overrides.get("accommodation_type", p.accommodation_type),
        already_at_start=overrides.get("already_at_start", p.already_at_start or False),
        return_to_start=overrides.get("return_to_start", True),
        locked_hotels=overrides.get("locked_hotels", {}),
        locked_destinations=overrides.get("locked_destinations", {}),
    )


@router.post("/chat", response_model=ChatResponse)
def chat(req: ChatRequest, db: Session = Depends(get_db)):
    history_dicts = [{"role": m.role, "content": m.content} for m in req.history]

    # Phase 1 & 2: Survey Data Collection (No itinerary exists yet)
    if not req.current_itinerary:
        try:
            curr_prof_dict = req.user_profile.model_dump() if req.user_profile else {}
            extraction = extract_user_profile(history_dicts, curr_prof_dict)
            profile = extraction.profile

            if not extraction.is_complete:
                return ChatResponse(
                    reply=extraction.ai_reply,
                    itinerary=None,
                    user_profile=profile,
                    updated=False
                )

            # Profile is complete! Generate the very first itinerary.
            recalc_req = _build_request_from_profile(profile)
            new_itin = recalculate_itinerary(db, recalc_req)
            return ChatResponse(
                reply=extraction.ai_reply, # Usually "Generating your itinerary now!"
                itinerary=new_itin,
                user_profile=profile,
                updated=True
            )

        except BudgetViolationError as e:
            return ChatResponse(reply=f"Oops! {str(e)}", itinerary=None, user_profile=req.user_profile, updated=False)
        except RoutingError as e:
            return ChatResponse(reply=f"Oops! {str(e)}", itinerary=None, user_profile=req.user_profile, updated=False)
        except Exception as e:
            logger.exception("Initial itinerary generation failed")
            return ChatResponse(reply="I'm sorry, I hit an unknown snag generating the route.", itinerary=None, user_profile=req.user_profile, updated=False)


    # Phase 3: Dynamic Re-planning & Explanation Engine
    profile = req.user_profile
    if not profile:
        profile = UserProfile() # Emergency fallback
    
    intent = parse_conversational_modification(req.message, history_dicts)
    logger.info("Modification intent: %s | preference=%s", intent.intent, intent.preference)

    overrides = {}
    if intent.intent == "modify_hotel":
        overrides["accommodation_type"] = intent.preference
        profile.accommodation_type = intent.preference
    elif intent.intent == "modify_activities":
        if intent.preference:
            pref_list = profile.travel_interests
            if intent.preference not in pref_list:
                pref_list.append(intent.preference)
            overrides["interests"] = pref_list
            profile.travel_interests = pref_list
    elif intent.intent == "change_budget" and intent.new_budget_lkr:
        overrides["budget_lkr"] = intent.new_budget_lkr
        profile.budget_lkr = intent.new_budget_lkr
    elif intent.intent == "modify_destination" and intent.new_destination:
        overrides["end_location"] = intent.new_destination
        profile.end_location = intent.new_destination
    elif intent.intent == "modify_days":
        if not intent.new_days:
            return ChatResponse(
                reply="How many days would you like? (1–14)",
                itinerary=None, user_profile=profile, updated=False,
            )
        new_days = max(1, min(14, intent.new_days))
        overrides["days"] = new_days
        profile.days = new_days
    elif intent.intent in ("ask_question", "confirm", "other"):
        # Smart fallback: if user mentions they're already at a location, update profile
        msg_lower = req.message.lower()
        if any(phrase in msg_lower for phrase in ["already at", "i am at", "i'm at", "currently at", "already here", "already there"]):
            profile.already_at_start = True
        return ChatResponse(reply=intent.ai_reply, itinerary=None, user_profile=profile, updated=False)

    old_total = req.current_itinerary.get("total_cost_lkr", 0)

    try:
        recalc_req = _build_request_from_profile(profile, overrides)
        new_itin = recalculate_itinerary(db, recalc_req)
        
        # Calculate explanation
        new_total = new_itin.total_cost_lkr
        explanation = explain_modification(old_total, new_total, profile.budget_lkr, error_message=None)

        # Merge explanation visually
        combined_reply = f"{intent.ai_reply}\n\n{explanation}"

        return ChatResponse(
            reply=combined_reply,
            itinerary=new_itin,
            user_profile=profile,
            updated=True
        )

    except BudgetViolationError as e:
        exp = explain_modification(old_total, 0, profile.budget_lkr, error_message=str(e))
        return ChatResponse(reply=f"{intent.ai_reply}\n\n{exp}", itinerary=None, user_profile=profile, updated=False)
    
    except RoutingError as e:
        exp = explain_modification(old_total, 0, profile.budget_lkr, error_message=str(e))
        return ChatResponse(reply=f"{intent.ai_reply}\n\n{exp}", itinerary=None, user_profile=profile, updated=False)

    except Exception as e:
        logger.exception("Recalculation failed")
        return ChatResponse(reply="I ran into a problem recalculating that. Try rephrasing? 😊", itinerary=None, user_profile=profile, updated=False)
