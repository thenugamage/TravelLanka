from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.schemas.itinerary import GenerateItineraryRequest
from app.schemas.itinerary_store import SavedItinerarySummary, SavedItineraryDetail
from app.services.itinerary_service import generate_itinerary, parse_itinerary_text
from app.services.itinerary_store_service import save_itinerary, list_saved_itineraries, get_saved_itinerary
from app.schemas.itinerary import GenerateItineraryRequest, GenerateItineraryTextRequest

router = APIRouter(prefix="/itinerary", tags=["Itinerary"])


@router.post("/generate")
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

    return {
        "total_cost_lkr": total,
        "remaining_budget_lkr": remaining,
        "cost_breakdown": breakdown,
        "legs": legs,
        "days": days,
        "notes": notes,
    }


# ✅ NEW: AI prompt endpoint (text -> constraints -> itinerary)
@router.post("/generate-text")
def generate_text(req: GenerateItineraryTextRequest, db: Session = Depends(get_db)):
    parsed = parse_itinerary_text(db, req.text)

    total, remaining, breakdown, legs, days, notes = generate_itinerary(
        db=db,
        days=parsed["days"],
        budget_lkr=parsed["budget_lkr"],
        group_size=parsed["group_size"],
        interests=parsed["interests"],
        start_location=parsed["start_location"],
    )

    return {
        "parsed_input": parsed,
        "total_cost_lkr": total,
        "remaining_budget_lkr": remaining,
        "cost_breakdown": breakdown,
        "legs": legs,
        "days": days,
        "notes": notes,
    }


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
            "hotel": breakdown.get("hotel", 0),
            "food": breakdown.get("food", 0),
            "activities": breakdown.get("activities", 0),
            "transport": breakdown.get("transport", 0),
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