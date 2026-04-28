from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from app.core.db import get_db

from app.schemas.itinerary import (
    GenerateItineraryRequest,
    GenerateItineraryTextRequest,
    RecalculateItineraryRequest,
    GenerateItineraryResponse,
    BudgetViolationError,
    RoutingError,
)
from app.schemas.itinerary_store import SavedItinerarySummary, SavedItineraryDetail
from app.services.itinerary_service import generate_itinerary, recalculate_itinerary, parse_itinerary_text
from app.services.itinerary_store_service import save_itinerary, list_saved_itineraries, get_saved_itinerary

router = APIRouter(prefix="/itinerary", tags=["Itinerary"])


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
def generate_and_save(req: GenerateItineraryRequest, db: Session = Depends(get_db)):
    recalc_req = RecalculateItineraryRequest(
        **req.model_dump(),
        locked_destinations={},
        locked_hotels={}
    )
    resp = generate_itinerary(db, recalc_req)

    # Note: AI constraints allow budget overruns explicitly now so we just save whatever was generated.

    row = save_itinerary(
        db=db,
        days=req.days,
        budget_lkr=req.budget_lkr,
        group_size=req.group_size,
        interests=",".join(req.interests),
        start_location=req.start_location,
        total_cost_lkr=resp.total_cost_lkr,
        remaining_budget_lkr=resp.remaining_budget_lkr,
        cost_breakdown=resp.cost_breakdown.model_dump(),
        legs=[L.model_dump() for L in resp.legs],
        days_plan=[D.model_dump() for D in resp.days],
        notes=f"{resp.notes} | AI Feedback: {resp.feedback}",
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