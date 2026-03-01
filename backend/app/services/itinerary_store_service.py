from sqlalchemy.orm import Session
from app.models.itinerary_plan import ItineraryPlan


def save_itinerary(
    db: Session,
    days: int,
    budget_lkr: float,
    group_size: int,
    interests: list,
    start_location: str,
    total_cost_lkr: float,
    remaining_budget_lkr: float,
    cost_breakdown: dict,
    legs: list,
    days_plan: list,
    notes: str,
) -> ItineraryPlan:
    row = ItineraryPlan(
        days=days,
        budget_lkr=budget_lkr,
        group_size=group_size,
        interests=",".join([i.strip() for i in interests]) if interests else "",
        start_location=start_location,
        total_cost_lkr=total_cost_lkr,
        remaining_budget_lkr=remaining_budget_lkr,
        cost_breakdown=cost_breakdown,
        legs=legs,
        days_plan=days_plan,
        notes=notes or "",
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return row


def list_saved_itineraries(db: Session) -> list[ItineraryPlan]:
    return (
        db.query(ItineraryPlan)
        .order_by(ItineraryPlan.id.desc())
        .all()
    )


def get_saved_itinerary(db: Session, itinerary_id: int) -> ItineraryPlan | None:
    return db.query(ItineraryPlan).filter(ItineraryPlan.id == itinerary_id).first()