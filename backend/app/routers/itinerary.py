from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.schemas.itinerary import GenerateItineraryRequest, GenerateItineraryResponse, ItineraryLeg, ItineraryDay
from app.services.itinerary_service import generate_itinerary
from sqlalchemy import Column, Integer, String, Float
from app.core.db import Base   # ✅ FIXED IMPORT

router = APIRouter(prefix="/itinerary", tags=["itinerary"])

@router.post("/generate", response_model=GenerateItineraryResponse)
def generate(req: GenerateItineraryRequest, db: Session = Depends(get_db)):
    total, remaining, legs, days = generate_itinerary(
        db=db,
        days=req.days,
        budget_lkr=req.budget_lkr,
        group_size=req.group_size,
        interests=req.interests,
        start_location=req.start_location,
    )

    if total > req.budget_lkr:
        raise HTTPException(
            status_code=400,
            detail=f"Cannot generate within budget. Needed {total:.0f} LKR but budget is {req.budget_lkr:.0f} LKR."
        )

    return GenerateItineraryResponse(
        total_cost_lkr=total,
        remaining_budget_lkr=remaining,
        legs=[ItineraryLeg(**l) for l in legs],
        days=[ItineraryDay(**d) for d in days],
        notes="MVP plan generated. Next step: CSP backtracking."
    )