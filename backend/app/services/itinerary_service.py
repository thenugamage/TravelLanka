from __future__ import annotations

from dataclasses import dataclass
from typing import List, Optional, Tuple, Dict, Set

from sqlalchemy.orm import Session

from app.core.mvp import MVP_DESTINATION_IDS
from app.models.destination import Destination
from app.models.transport_edge import TransportEdge

# MVP cost assumptions (for interim demo)
DEFAULT_HOTEL_PER_NIGHT = 6000.0
DEFAULT_FOOD_PER_DAY_PER_PERSON = 2500.0
DEFAULT_ACTIVITIES_PER_DAY_PER_PERSON = 1500.0

# Feasibility constraint: max travel hours per day
MAX_TRAVEL_HOURS_PER_DAY = 6.0


@dataclass(frozen=True)
class Leg:
    from_place: str
    to_place: str
    transport_type: str
    duration_hours: float
    cost_lkr: float


def _get_destination(db: Session, name: str) -> Optional[Destination]:
    return db.query(Destination).filter(Destination.name == name).first()


def _get_mvp_destination(db: Session, name: str, allowed_ids: Set[int]) -> Optional[Destination]:
    d = _get_destination(db, name)
    if not d:
        return None
    return d if d.id in allowed_ids else None


def _outgoing_legs(db: Session, from_name: str, allowed_ids: Set[int]) -> List[Leg]:
    """
    Return outgoing transport legs ONLY within allowed_ids.
    This prevents junk destinations (TBD, duplicates) from being used in routing.
    """
    from_d = _get_mvp_destination(db, from_name, allowed_ids)
    if not from_d:
        return []

    edges = (
        db.query(TransportEdge)
        .filter(TransportEdge.from_destination_id == from_d.id)
        .filter(TransportEdge.to_destination_id.in_(list(allowed_ids)))
        .all()
    )
    if not edges:
        return []

    to_ids = [e.to_destination_id for e in edges]
    dests = db.query(Destination).filter(Destination.id.in_(to_ids)).all()
    id_to_name = {d.id: d.name for d in dests}

    legs: List[Leg] = []
    for e in edges:
        to_name = id_to_name.get(e.to_destination_id)
        if not to_name:
            continue
        legs.append(
            Leg(
                from_place=from_name,
                to_place=to_name,
                transport_type=e.transport_type,
                duration_hours=float(e.duration_hours),
                cost_lkr=float(e.cost_lkr),
            )
        )
    return legs


def _interest_score(db: Session, place: str, interests: List[str], allowed_ids: Set[int]) -> int:
    if not interests:
        return 0
    d = _get_mvp_destination(db, place, allowed_ids)
    if not d:
        return 0
    tags = (d.tags or "").lower()
    wants = [i.lower() for i in interests]
    return sum(1 for w in wants if w in tags)


def _fixed_costs(days: int, group_size: int) -> Dict[str, float]:
    hotel_nights = max(days - 1, 1)
    hotel = DEFAULT_HOTEL_PER_NIGHT * hotel_nights
    food = DEFAULT_FOOD_PER_DAY_PER_PERSON * days * group_size
    activities = DEFAULT_ACTIVITIES_PER_DAY_PER_PERSON * days * group_size
    return {"hotel": float(hotel), "food": float(food), "activities": float(activities)}


def _route_search(
    db: Session,
    start: str,
    legs_needed: int,
    interests: List[str],
    budget_remaining_for_transport: float,
    allowed_ids: Set[int],
) -> Tuple[List[str], List[Leg], float]:
    """
    Simple CSP-style backtracking:
    - Choose a route with `legs_needed` legs
    - Each leg duration <= MAX_TRAVEL_HOURS_PER_DAY (feasibility)
    - Total transport cost <= budget_remaining_for_transport (hard constraint)
    - ONLY use destinations within allowed_ids (MVP 18)
    - Objective: maximize interest score; tie-break: lower cost
    """

    # start must be MVP
    if not _get_mvp_destination(db, start, allowed_ids):
        return [start], [], 0.0

    best_places: List[str] = [start]
    best_legs: List[Leg] = []
    best_score: int = _interest_score(db, start, interests, allowed_ids)
    best_cost: float = 0.0

    visited = set([start])

    def backtrack(
        current: str,
        depth: int,
        cost_so_far: float,
        score_so_far: int,
        path_places: List[str],
        path_legs: List[Leg],
    ):
        nonlocal best_places, best_legs, best_score, best_cost

        if depth == legs_needed:
            if score_so_far > best_score or (
                score_so_far == best_score and (best_legs == [] or cost_so_far < best_cost)
            ):
                best_places = path_places[:]
                best_legs = path_legs[:]
                best_score = score_so_far
                best_cost = cost_so_far
            return

        candidates = _outgoing_legs(db, current, allowed_ids)
        candidates = [c for c in candidates if c.duration_hours <= MAX_TRAVEL_HOURS_PER_DAY]

        candidates.sort(
            key=lambda c: (-_interest_score(db, c.to_place, interests, allowed_ids), c.cost_lkr)
        )

        for leg in candidates:
            if cost_so_far + leg.cost_lkr > budget_remaining_for_transport:
                continue

            # avoid loops when possible
            if leg.to_place in visited and len(candidates) > 1:
                continue

            added_score = _interest_score(db, leg.to_place, interests, allowed_ids)

            visited.add(leg.to_place)
            path_places.append(leg.to_place)
            path_legs.append(leg)

            backtrack(
                current=leg.to_place,
                depth=depth + 1,
                cost_so_far=cost_so_far + leg.cost_lkr,
                score_so_far=score_so_far + added_score,
                path_places=path_places,
                path_legs=path_legs,
            )

            path_places.pop()
            path_legs.pop()
            visited.discard(leg.to_place)

    backtrack(
        current=start,
        depth=0,
        cost_so_far=0.0,
        score_so_far=best_score,
        path_places=[start],
        path_legs=[],
    )

    return best_places, best_legs, float(best_cost)


def generate_itinerary(
    db: Session,
    days: int,
    budget_lkr: float,
    group_size: int,
    interests: List[str],
    start_location: str,
):
    allowed_ids = MVP_DESTINATION_IDS

    # Hard constraint: start must be one of MVP 18 destinations
    if not _get_mvp_destination(db, start_location, allowed_ids):
        return (
            0.0,
            float(budget_lkr),
            {"hotel": 0.0, "food": 0.0, "activities": 0.0, "transport": 0.0},
            [],
            [],
            f"Start location '{start_location}' is not in the MVP 18 destinations. Please pick one of the seeded MVP destinations.",
        )

    # 1) Fixed costs
    fixed = _fixed_costs(days=days, group_size=group_size)
    fixed_total = fixed["hotel"] + fixed["food"] + fixed["activities"]

    # Hard constraint: impossible even before transport
    if fixed_total > budget_lkr:
        total = float(fixed_total)
        remaining = float(budget_lkr - total)
        breakdown = {
            "hotel": fixed["hotel"],
            "food": fixed["food"],
            "activities": fixed["activities"],
            "transport": 0.0,
        }
        return total, remaining, breakdown, [], [], (
            "Budget too low for base costs (hotel + food + activities). "
            "Increase budget or reduce days/group size."
        )

    # 2) Route planning for transport (MVP 18 only)
    legs_needed = max(days - 1, 0)
    transport_budget = float(budget_lkr - fixed_total)

    places, route_legs, transport_cost = _route_search(
        db=db,
        start=start_location,
        legs_needed=legs_needed,
        interests=interests,
        budget_remaining_for_transport=transport_budget,
        allowed_ids=allowed_ids,
    )

    # Hard constraint: if we needed travel legs but couldn't find any feasible route
    if legs_needed > 0 and len(route_legs) == 0:
        breakdown = {
            "hotel": float(fixed["hotel"]),
            "food": float(fixed["food"]),
            "activities": float(fixed["activities"]),
            "transport": 0.0,
        }
        total = float(fixed_total)
        remaining = float(budget_lkr - total)
        return (
            total,
            remaining,
            breakdown,
            [],
            [],
            "No feasible transport route found within MVP destinations for the requested number of days (legs). "
            "Try fewer days, higher budget, or a different start location.",
        )

    # 3) Day plans (base place per day)
    day_plans: List[Dict] = []
    per_day_food = DEFAULT_FOOD_PER_DAY_PER_PERSON * group_size
    per_day_acts = DEFAULT_ACTIVITIES_PER_DAY_PER_PERSON * group_size
    per_night_hotel = DEFAULT_HOTEL_PER_NIGHT

    for day in range(1, days + 1):
        base = places[min(day - 1, len(places) - 1)]

        # hotel cost is for nights; MVP: charge per night except last day
        hotel_part = per_night_hotel if day < days or days == 1 else 0.0

        # transport leg cost: the travel that takes you to next base (day-1 leg)
        leg_part = route_legs[day - 1].cost_lkr if day - 1 < len(route_legs) else 0.0

        day_cost = float(hotel_part + per_day_food + per_day_acts + leg_part)

        day_plans.append(
            {
                "day": day,
                "base": base,
                "morning": f"Explore {base} (local experience)",
                "afternoon": f"Visit a popular spot in {base}",
                "evening": f"Try authentic local food in {base}",
                "day_cost_lkr": day_cost,
            }
        )

    breakdown = {
        "hotel": float(fixed["hotel"]),
        "food": float(fixed["food"]),
        "activities": float(fixed["activities"]),
        "transport": float(transport_cost),
    }

    total = float(fixed_total + transport_cost)
    remaining = float(budget_lkr - total)

    notes = "Generated with hard budget constraint + transport feasibility + MVP 18 destinations filter (CSP-style backtracking)."

    # router expects legs as dict list
    legs_out = [l.__dict__ for l in route_legs]

    return total, remaining, breakdown, legs_out, day_plans, notes