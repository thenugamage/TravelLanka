from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.schemas.itinerary import (
    GenerateItineraryRequest,
    GenerateItineraryResponse,
    CostBreakdown,
    ItineraryLeg,
    ItineraryDay,
)
from app.schemas.itinerary_store import SavedItinerarySummary, SavedItineraryDetail
from app.services.itinerary_service import generate_itinerary
from app.services.itinerary_store_service import save_itinerary, list_saved_itineraries, get_saved_itinerary

router = APIRouter(prefix="/itinerary", tags=["itinerary"])


@router.post("/generate", response_model=GenerateItineraryResponse)
def generate(req: GenerateItineraryRequest, db: Session = Depends(get_db)):
    total, remaining, breakdown, legs, days, notes = generate_itinerary(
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
            detail=f"Cannot generate within budget. Needed {total:.0f} LKR but budget is {req.budget_lkr:.0f} LKR.",
        )

    return GenerateItineraryResponse(
        total_cost_lkr=total,
        remaining_budget_lkr=remaining,
        cost_breakdown=CostBreakdown(
            hotel_lkr=breakdown["hotel"],
            food_lkr=breakdown["food"],
            activities_lkr=breakdown["activities"],
            transport_lkr=breakdown["transport"],
            total_lkr=total,
        ),
        legs=[ItineraryLeg(**l) for l in legs],
        days=[ItineraryDay(**d) for d in days],
        notes=notes,
    )


@router.post("/generate-save", response_model=SavedItineraryDetail)
def generate_and_save(req: GenerateItineraryRequest, db: Session = Depends(get_db)):
    total, remaining, breakdown, legs, days_plan, notes = generate_itinerary(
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
            detail=f"Cannot generate within budget. Needed {total:.0f} LKR but budget is {req.budget_lkr:.0f} LKR.",
        )

    row = save_itinerary(
        db=db,
        days=req.days,
        budget_lkr=req.budget_lkr,
        group_size=req.group_size,
        interests=req.interests,
        start_location=req.start_location,
        total_cost_lkr=total,
        remaining_budget_lkr=remaining,
        cost_breakdown={
            "hotel": breakdown["hotel"],
            "food": breakdown["food"],
            "activities": breakdown["activities"],
            "transport": breakdown["transport"],
            "total": total,
        },
        legs=legs,
        days_plan=days_plan,
        notes=notes or "",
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
def saved_list(db: Session = Depends(get_db)):
    rows = list_saved_itineraries(db)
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
def saved_get(itinerary_id: int, db: Session = Depends(get_db)):
    r = get_saved_itinerary(db, itinerary_id)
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