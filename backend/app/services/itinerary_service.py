from sqlalchemy.orm import Session
from app.models.destination import Destination
from app.models.transport_edge import TransportEdge

# MVP cost assumptions (later we can make these dynamic / per destination)
DEFAULT_HOTEL_PER_NIGHT = 6000
DEFAULT_FOOD_PER_DAY_PER_PERSON = 2500
DEFAULT_ACTIVITIES_PER_DAY_PER_PERSON = 1500


def pick_next_destination(db: Session, current_name: str, interests: list[str]) -> str:
    """
    Updated: pick next destination ONLY from reachable transport_edges
    (so legs won't be empty and itinerary will actually move).
    """
    current = db.query(Destination).filter(Destination.name == current_name).first()
    if not current:
        return current_name

    # all outgoing edges from current
    edges = (
        db.query(TransportEdge)
        .filter(TransportEdge.from_destination_id == current.id)
        .all()
    )

    if not edges:
        return current_name

    to_ids = [e.to_destination_id for e in edges]
    candidates = db.query(Destination).filter(Destination.id.in_(to_ids)).all()

    if not candidates:
        return current_name

    # try match interest tags first
    if interests:
        interests_lower = [i.lower() for i in interests]
        for d in candidates:
            tags = (d.tags or "").lower()
            if any(i in tags for i in interests_lower):
                return d.name

    # fallback: first reachable destination
    return candidates[0].name


def find_leg(db: Session, from_name: str, to_name: str):
    """
    Find a direct transport edge (from -> to). If not found, try reverse for MVP.
    Returns tuple: (from, to, type, duration, cost) or None.
    """
    from_d = db.query(Destination).filter(Destination.name == from_name).first()
    to_d = db.query(Destination).filter(Destination.name == to_name).first()
    if not from_d or not to_d:
        return None

    edge = (
        db.query(TransportEdge)
        .filter(
            TransportEdge.from_destination_id == from_d.id,
            TransportEdge.to_destination_id == to_d.id,
        )
        .first()
    )

    if edge:
        return (from_name, to_name, edge.transport_type, edge.duration_hours, edge.cost_lkr)

    # try reverse (MVP convenience)
    edge_rev = (
        db.query(TransportEdge)
        .filter(
            TransportEdge.from_destination_id == to_d.id,
            TransportEdge.to_destination_id == from_d.id,
        )
        .first()
    )
    if edge_rev:
        return (to_name, from_name, edge_rev.transport_type, edge_rev.duration_hours, edge_rev.cost_lkr)

    return None


def generate_itinerary(
    db: Session,
    days: int,
    budget_lkr: float,
    group_size: int,
    interests: list[str],
    start_location: str,
):
    current = start_location
    legs: list[dict] = []
    day_plans: list[dict] = []

    # baseline costs (simple MVP)
    hotel_cost = DEFAULT_HOTEL_PER_NIGHT * max(days - 1, 1)
    food_cost = DEFAULT_FOOD_PER_DAY_PER_PERSON * days * group_size
    act_cost = DEFAULT_ACTIVITIES_PER_DAY_PER_PERSON * days * group_size

    transport_cost = 0.0

    for day in range(1, days + 1):
        # create day plan (placeholder)
        day_plans.append(
            {
                "day": day,
                "base": current,
                "morning": f"Explore {current} (budget activity)",
                "afternoon": f"Visit a local spot in {current}",
                "evening": f"Try local food in {current}",
            }
        )

        # move to next place except last day
        if day < days:
            nxt = pick_next_destination(db, current, interests)

            # if can't move, stay
            if nxt == current:
                continue

            leg = find_leg(db, current, nxt)
            if not leg:
                # if no edge found, stay (MVP safe fallback)
                continue

            from_p, to_p, ttype, dur, cost = leg
            legs.append(
                {
                    "from_place": from_p,
                    "to_place": to_p,
                    "transport_type": ttype,
                    "duration_hours": float(dur),
                    "cost_lkr": float(cost),
                }
            )
            transport_cost += float(cost)
            current = nxt

    total = float(hotel_cost + food_cost + act_cost + transport_cost)
    remaining = float(budget_lkr - total)

    return total, remaining, legs, day_plans