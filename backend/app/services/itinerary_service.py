from __future__ import annotations

from dataclasses import dataclass
from typing import List, Optional, Tuple, Dict, Set
import re


from sqlalchemy.orm import Session
from app.services.llm_prompt_parser import parse_prompt_with_llm

from app.core.mvp import MVP_DESTINATION_IDS
from app.models.destination import Destination
from app.models.transport_edge import TransportEdge
from app.services.google_maps import google_maps_service

import logging
logger = logging.getLogger(__name__)

# ===============================
# MVP COST ASSUMPTIONS
# ===============================

DEFAULT_HOTEL_PER_NIGHT = 6000.0
DEFAULT_FOOD_PER_DAY_PER_PERSON = 2500.0
DEFAULT_ACTIVITIES_PER_DAY_PER_PERSON = 1500.0

MAX_TRAVEL_HOURS_PER_DAY = 6.0


# ===============================
# DATA STRUCTURES
# ===============================

@dataclass(frozen=True)
class Leg:
    from_place: str
    to_place: str
    transport_type: str
    duration_hours: float
    cost_lkr: float


# ===============================
# INTERNAL HELPERS
# ===============================

def _get_destination(db: Session, name: str) -> Optional[Destination]:
    return db.query(Destination).filter(Destination.name == name).first()


def _get_mvp_destination(db: Session, name: str, allowed_ids: Set[int]) -> Optional[Destination]:
    d = _get_destination(db, name)
    if not d:
        return None
    return d if d.id in allowed_ids else None


def _outgoing_legs(db: Session, from_name: str, allowed_ids: Set[int]) -> List[Leg]:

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

    return {
        "hotel": float(hotel),
        "food": float(food),
        "activities": float(activities),
    }


# ===============================
# MAIN CSP ROUTE SEARCH
# ===============================

def _route_search(
    db: Session,
    start: str,
    legs_needed: int,
    interests: List[str],
    budget_remaining_for_transport: float,
    allowed_ids: Set[int],
) -> Tuple[List[str], List[Leg], float]:

    if not _get_mvp_destination(db, start, allowed_ids):
        return [start], [], 0.0

    best_places = [start]
    best_legs: List[Leg] = []
    best_score = _interest_score(db, start, interests, allowed_ids)
    best_cost = 0.0

    visited = set([start])

    def backtrack(current, depth, cost_so_far, score_so_far, path_places, path_legs):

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

        candidates = [
            c for c in candidates
            if c.duration_hours <= MAX_TRAVEL_HOURS_PER_DAY
        ]

        candidates.sort(
            key=lambda c: (-_interest_score(db, c.to_place, interests, allowed_ids), c.cost_lkr)
        )

        for leg in candidates:

            if cost_so_far + leg.cost_lkr > budget_remaining_for_transport:
                continue

            if leg.to_place in visited and len(candidates) > 1:
                continue

            added_score = _interest_score(db, leg.to_place, interests, allowed_ids)

            visited.add(leg.to_place)
            path_places.append(leg.to_place)
            path_legs.append(leg)

            backtrack(
                leg.to_place,
                depth + 1,
                cost_so_far + leg.cost_lkr,
                score_so_far + added_score,
                path_places,
                path_legs,
            )

            path_places.pop()
            path_legs.pop()
            visited.discard(leg.to_place)

    backtrack(start, 0, 0.0, best_score, [start], [])

    return best_places, best_legs, float(best_cost)


# ===============================
# PUBLIC FUNCTION
# ===============================

def generate_itinerary(
    db: Session,
    days: int,
    budget_lkr: float,
    group_size: int,
    interests: List[str],
    start_location: str,
):

    allowed_ids = MVP_DESTINATION_IDS

    if not _get_mvp_destination(db, start_location, allowed_ids):
        return 0.0, budget_lkr, {}, [], [], "Invalid start location."

    fixed = _fixed_costs(days, group_size)
    fixed_total = fixed["hotel"] + fixed["food"] + fixed["activities"]

    if fixed_total > budget_lkr:
        return fixed_total, budget_lkr - fixed_total, fixed, [], [], "Budget too low."

    legs_needed = max(days - 1, 0)
    transport_budget = budget_lkr - fixed_total

    places, route_legs, transport_cost = _route_search(
        db,
        start_location,
        legs_needed,
        interests,
        transport_budget,
        allowed_ids,
    )

    day_plans = []

    for day in range(1, days + 1):
        base = places[min(day - 1, len(places) - 1)]

        day_cost = (
            DEFAULT_FOOD_PER_DAY_PER_PERSON * group_size
            + DEFAULT_ACTIVITIES_PER_DAY_PER_PERSON * group_size
        )

        # Enrichment with Live Data (Phase 2)
        live_info = {}
        dest_obj = _get_mvp_destination(db, base, allowed_ids)
        if dest_obj and dest_obj.google_place_id:
            details = google_maps_service.get_place_details(dest_obj.google_place_id)
            if details:
                live_info = {
                    "rating": details.get("rating"),
                    "photo_url": details.get("url"), # Placeholder for the Maps URL
                    "status": details.get("business_status")
                }

        day_plans.append({
            "day": day,
            "base": base,
            "morning": f"Explore {base}",
            "afternoon": f"Visit attractions in {base}",
            "evening": f"Local food experience in {base}",
            "day_cost_lkr": day_cost,
            "live_data": live_info
        })

    total = fixed_total + transport_cost
    remaining = budget_lkr - total

    breakdown = {
        "hotel": fixed["hotel"],
        "food": fixed["food"],
        "activities": fixed["activities"],
        "transport": transport_cost,
    }

    notes = "Generated using CSP-style route search with hard budget constraint."

    legs_out = [l.__dict__ for l in route_legs]

    return total, remaining, breakdown, legs_out, day_plans, notes


# ===============================
# SIMPLE AI PROMPT PARSER
# ===============================

def parse_itinerary_text(db: Session, text: str):
    try:
        parsed = parse_prompt_with_llm(text)
        return {
            "days": parsed.days,
            "budget_lkr": float(parsed.budget_lkr),
            "group_size": parsed.group_size,
            "interests": parsed.interests,
            "start_location": parsed.start_location,
            "source": "llm",
        }
    except Exception as e:
        logger.exception("LLM parse failed, falling back to regex")