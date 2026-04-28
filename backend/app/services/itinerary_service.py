from __future__ import annotations

import difflib
import logging
import math
from typing import Dict, List, Optional, Set, Tuple

import requests
from sqlalchemy.orm import Session

from app.core.config import GOOGLE_MAP_BACKEND_KEY
from app.services.stayeasy_client import StayEasyCache, fetch_all_hotels, pick_best
from app.core.mvp import MVP_DESTINATION_IDS
from app.models.attraction import Attraction
from app.models.destination import Destination
from app.models.hotel import Hotel
from app.schemas.itinerary import (
    AttractionItem,
    BudgetViolationError,
    CostBreakdown,
    GenerateItineraryResponse,
    HotelItem,
    ItineraryDay,
    ItineraryLeg,
    RecalculateItineraryRequest,
    RoutingError,
)
from app.services.csp_solver import ItineraryCPS, TransportLeg
from app.services.transport_graph import is_reachable, load_transport_graph

logger = logging.getLogger(__name__)

MAX_TRAVEL_HOURS_PER_DAY = 5.5
MIN_SURVIVAL_COST_PER_DAY_PER_PERSON_LKR = 1500.0


# ── Destination lookup ────────────────────────────────────────────────────────

def _get_mvp_destination(
    db: Session, name: str, allowed_ids: Set[int]
) -> Optional[Destination]:
    """Finds a destination by name (exact ilike match, then fuzzy fallback)."""
    d = db.query(Destination).filter(Destination.name.ilike(f"%{name}%")).first()
    if d:
        return d if d.id in allowed_ids else None

    all_dests = db.query(Destination).all()
    matches = difflib.get_close_matches(
        name, [dest.name for dest in all_dests], n=1, cutoff=0.65
    )
    if matches:
        for dest in all_dests:
            if dest.name == matches[0]:
                return dest if dest.id in allowed_ids else None
    return None


# ── Distance / routing fallback ───────────────────────────────────────────────

def _haversine(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    R = 6371.0
    if not all([lat1, lon1, lat2, lon2]):
        return 100.0
    phi1, phi2 = math.radians(lat1), math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlambda = math.radians(lon2 - lon1)
    a = (
        math.sin(dphi / 2.0) ** 2
        + math.cos(phi1) * math.cos(phi2) * math.sin(dlambda / 2.0) ** 2
    )
    return R * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def _get_driving_info(
    lat1: float, lon1: float, lat2: float, lon2: float
) -> Tuple[float, float]:
    """Returns (duration_hours, distance_km). Falls back to Haversine estimate."""
    if GOOGLE_MAP_BACKEND_KEY:
        url = (
            "https://maps.googleapis.com/maps/api/distancematrix/json"
            f"?origins={lat1},{lon1}&destinations={lat2},{lon2}"
            f"&key={GOOGLE_MAP_BACKEND_KEY}"
        )
        try:
            resp = requests.get(url, timeout=5).json()
            if resp.get("status") == "OK":
                element = resp["rows"][0]["elements"][0]
                if element.get("status") == "OK":
                    return (
                        round(element["duration"]["value"] / 3600.0, 1),
                        element["distance"]["value"] / 1000.0,
                    )
        except Exception as e:
            logger.error("Google Distance Matrix error: %s", e)

    dist = _haversine(lat1, lon1, lat2, lon2)
    return round((dist / 40.0) + 0.5, 1), dist


# ── Hotel / attraction selection ──────────────────────────────────────────────

def _select_hotel(
    db: Session,
    dest_id: int,
    accommodation_type: Optional[str],
    dest_name: Optional[str] = None,
    stayeasy_cache: Optional[StayEasyCache] = None,
) -> Optional[HotelItem]:
    # Try StayEasy cache first (pre-fetched, no extra HTTP call)
    if dest_name and stayeasy_cache is not None:
        candidates = stayeasy_cache.get(dest_name.lower(), [])
        live = pick_best(candidates, accommodation_type)
        if live:
            return HotelItem(
                id=live.id,
                name=live.name,
                lat=live.lat,
                lng=live.lng,
                photo_url=live.photo_url,
                price_per_night_lkr=live.price_per_night_lkr,
                rating=live.rating,
            )

    # Fallback: local DB
    candidates_db = db.query(Hotel).filter(Hotel.destination_id == dest_id).all()
    if not candidates_db:
        return None
    t = (accommodation_type or "").lower()
    if "luxury" in t or "resort" in t:
        candidates_db.sort(key=lambda h: h.price_per_night_lkr or 0, reverse=True)
    elif "budget" in t or "hostel" in t or "cheap" in t:
        candidates_db.sort(key=lambda h: h.price_per_night_lkr or 99_999)
    else:
        candidates_db.sort(key=lambda h: h.rating or 0, reverse=True)
    h = candidates_db[0]
    return HotelItem(
        id=h.id,
        name=h.name,
        lat=h.lat,
        lng=h.lng,
        photo_url=h.photo_url,
        price_per_night_lkr=h.price_per_night_lkr or 5000.0,
        rating=h.rating,
    )


def _select_attractions(
    db: Session, dest_id: int, interests: List[str], count: int = 4,
    used_ids: Optional[Set[int]] = None,
) -> List[AttractionItem]:
    atts = db.query(Attraction).filter(Attraction.destination_id == dest_id).all()
    if not atts:
        return []

    if used_ids:
        atts = [a for a in atts if a.id not in used_ids]

    def score(a: Attraction) -> float:
        cat = (a.category or "").lower()
        if any(i.lower() in cat for i in interests):
            return 10.0 + (a.rating or 0)
        return float(a.rating or 0)

    atts.sort(key=score, reverse=True)
    return [
        AttractionItem(
            id=a.id,
            name=a.name,
            lat=a.lat,
            lng=a.lng,
            photo_url=a.photo_url,
            category=a.category,
        )
        for a in atts[:count]
    ]


# ── CSP data pre-loaders ──────────────────────────────────────────────────────

def _load_hotel_costs(
    db: Session,
    allowed_ids: Set[int],
    accommodation_type: Optional[str],
    id_to_name: Optional[Dict[int, str]] = None,
    stayeasy_cache: Optional[StayEasyCache] = None,
) -> Dict[int, float]:
    """
    Hotel cost lookup per destination.
    Prefers StayEasy cache (single pre-fetched bulk call); falls back to local DB.
    """
    # DB fallback data loaded once
    all_hotels = (
        db.query(Hotel).filter(Hotel.destination_id.in_(list(allowed_ids))).all()
    )
    by_dest: Dict[int, List[Hotel]] = {}
    for h in all_hotels:
        by_dest.setdefault(h.destination_id, []).append(h)

    t = (accommodation_type or "").lower()
    costs: Dict[int, float] = {}

    for dest_id in allowed_ids:
        dest_name = (id_to_name or {}).get(dest_id)

        # Try StayEasy cache (no extra HTTP call — already fetched once)
        if dest_name and stayeasy_cache is not None:
            live_list = stayeasy_cache.get(dest_name.lower(), [])
            live = pick_best(live_list, accommodation_type)
            if live:
                costs[dest_id] = live.price_per_night_lkr
                continue

        # DB fallback
        candidates = list(by_dest.get(dest_id, []))
        if not candidates:
            costs[dest_id] = 5000.0
            continue
        if "luxury" in t or "resort" in t:
            candidates.sort(key=lambda h: h.price_per_night_lkr or 0, reverse=True)
        elif "budget" in t or "hostel" in t or "cheap" in t:
            candidates.sort(key=lambda h: h.price_per_night_lkr or 99_999)
        else:
            candidates.sort(key=lambda h: h.rating or 0, reverse=True)
        costs[dest_id] = candidates[0].price_per_night_lkr or 5000.0

    return costs


def _load_interest_scores(
    db: Session, allowed_ids: Set[int], interests: List[str]
) -> Dict[int, int]:
    """Interest tag-match count per destination, used to order CSP candidates."""
    if not interests:
        return {d: 0 for d in allowed_ids}
    dests = (
        db.query(Destination).filter(Destination.id.in_(list(allowed_ids))).all()
    )
    return {
        d.id: sum(1 for w in interests if w.lower() in (d.tags or "").lower())
        for d in dests
    }


# ── Gemini feedback (non-blocking) ────────────────────────────────────────────

def _generate_feedback(
    place_names: List[str],
    days: int,
    total_cost: float,
    budget: float,
    accommodation_type: Optional[str],
    group_size: int,
) -> str:
    pct = round((total_cost / budget) * 100) if budget > 0 else 0
    fallback = (
        f"Your {days}-day itinerary visits {', '.join(place_names)}. "
        f"Total: LKR {total_cost:,.0f} ({pct}% of budget used)."
    )
    try:
        from app.services.llm_prompt_parser import generate_plan_feedback
        return generate_plan_feedback(
            place_names, days, total_cost, budget, accommodation_type, group_size
        )
    except Exception:
        return fallback


# ── Core planner ──────────────────────────────────────────────────────────────

def recalculate_itinerary(
    db: Session, req: RecalculateItineraryRequest
) -> GenerateItineraryResponse:
    allowed_ids = MVP_DESTINATION_IDS

    # 1. Resolve start / end destinations
    start_obj = _get_mvp_destination(db, req.start_location, allowed_ids)
    if not start_obj:
        raise RoutingError(
            f"Starting point '{req.start_location}' is not in our destination database."
        )

    end_name = req.end_location or req.start_location
    end_obj = _get_mvp_destination(db, end_name, allowed_ids)
    if not end_obj:
        raise RoutingError(
            f"End destination '{end_name}' is not in our destination database."
        )

    # 2. Load transport graph
    edges = load_transport_graph(db, allowed_ids)

    # 3. If end_id is not graph-reachable from start_id, add a virtual direct edge
    #    using Google Distance Matrix (or Haversine fallback).
    if not is_reachable(edges, start_obj.id, end_obj.id):
        est_hours, dist_km = _get_driving_info(
            start_obj.lat, start_obj.lng, end_obj.lat, end_obj.lng
        )
        if est_hours > MAX_TRAVEL_HOURS_PER_DAY * 3:
            raise RoutingError(
                f"No feasible route from {start_obj.name} to {end_obj.name}. "
                f"The estimated driving time alone is ~{est_hours:.0f} h."
            )
        est_cost = max(dist_km * 120.0, 1500.0)
        edges[start_obj.id].append(
            (end_obj.id, "private transfer", est_hours, est_cost)
        )
        edges[end_obj.id].append(
            (start_obj.id, "private transfer", est_hours, est_cost)
        )

    # 4. Pre-load destination name map (used for StayEasy lookups + day builder)
    all_dests = (
        db.query(Destination).filter(Destination.id.in_(list(allowed_ids))).all()
    )
    id_to_dest: Dict[int, Destination] = {d.id: d for d in all_dests}
    id_to_name: Dict[int, str] = {d.id: d.name for d in all_dests}

    # 5. Fetch all StayEasy hotel data in a single HTTP call (falls back to {} on failure)
    stayeasy_cache = fetch_all_hotels()

    # 6. Pre-load domain data for the CSP (hotel costs from StayEasy cache or DB)
    hotel_costs = _load_hotel_costs(db, allowed_ids, req.accommodation_type, id_to_name, stayeasy_cache)
    interest_scores = _load_interest_scores(db, allowed_ids, req.interests)

    # 7. Run the Constraint Satisfaction solver
    csp = ItineraryCPS(
        days=req.days,
        budget_lkr=req.budget_lkr,
        group_size=req.group_size,
        start_id=start_obj.id,
        end_id=end_obj.id,
        allowed_ids=allowed_ids,
        edges=edges,
        hotel_costs=hotel_costs,
        interest_scores=interest_scores,
    )
    dest_ids, csp_legs = csp.solve()

    # 8. Aggregate fixed costs
    transport_cost = sum(
        leg.cost_lkr for leg in csp_legs if leg.transport_type != "stay"
    )
    total_hotel_cost = sum(hotel_costs.get(did, 5000.0) for did in dest_ids)
    fixed_expenses = transport_cost + total_hotel_cost

    available_for_living = req.budget_lkr - fixed_expenses
    absolute_survival = (
        MIN_SURVIVAL_COST_PER_DAY_PER_PERSON_LKR * req.days * req.group_size
    )

    if available_for_living < absolute_survival:
        raise BudgetViolationError(
            f"After hotels ({total_hotel_cost:,.0f} LKR) and transport "
            f"({transport_cost:,.0f} LKR), only "
            f"{max(available_for_living, 0):,.0f} LKR remains — less than the "
            f"minimum {absolute_survival:,.0f} LKR needed for food and activities "
            f"over {req.days} days."
        )

    food_total = available_for_living * 0.6
    activities_total = available_for_living * 0.4
    food_per_day = food_total / req.days
    act_per_day = activities_total / req.days

    # 9. Build per-day plans
    day_plans: List[ItineraryDay] = []
    used_att_ids: dict[int, set[int]] = {}  # dest_id → set of already-shown attraction IDs
    for day_num, dest_id in enumerate(dest_ids, start=1):
        dest = id_to_dest.get(dest_id)
        hotel = _select_hotel(db, dest_id, req.accommodation_type, dest.name if dest else None, stayeasy_cache) if dest else None
        hotel_today = hotel_costs.get(dest_id, 5000.0)
        already_used = used_att_ids.get(dest_id, set())
        all_atts = _select_attractions(db, dest_id, req.interests, used_ids=already_used) if dest else []
        used_att_ids.setdefault(dest_id, set()).update(a.id for a in all_atts)
        day_plans.append(
            ItineraryDay(
                day=day_num,
                base=dest.name if dest else f"Destination {dest_id}",
                base_lat=dest.lat if dest else None,
                base_lng=dest.lng if dest else None,
                hotel=hotel,
                morning=all_atts[:2],
                afternoon=all_atts[2:4],
                evening="Explore local food and evening atmosphere.",
                day_cost_lkr=hotel_today + food_per_day + act_per_day,
            )
        )

    # 10. Build transport legs for the response (skip "stay" legs)
    legs_out: List[ItineraryLeg] = [
        ItineraryLeg(
            from_place=(id_to_dest[leg.from_id].name if leg.from_id in id_to_dest else str(leg.from_id)),
            to_place=(id_to_dest[leg.to_id].name if leg.to_id in id_to_dest else str(leg.to_id)),
            transport_type=leg.transport_type,
            duration_hours=leg.duration_hours,
            cost_lkr=leg.cost_lkr,
        )
        for leg in csp_legs
        if leg.transport_type != "stay"
    ]

    final_total = fixed_expenses + available_for_living
    breakdown = CostBreakdown(
        hotel_lkr=total_hotel_cost,
        food_lkr=food_total,
        activities_lkr=activities_total,
        transport_lkr=transport_cost,
        total_lkr=final_total,
    )

    # 11. Generate Gemini feedback summary
    place_names = [
        id_to_dest[did].name for did in dict.fromkeys(dest_ids) if did in id_to_dest
    ]
    feedback = _generate_feedback(
        place_names, req.days, final_total, req.budget_lkr,
        req.accommodation_type, req.group_size,
    )

    return GenerateItineraryResponse(
        total_cost_lkr=final_total,
        remaining_budget_lkr=req.budget_lkr - final_total,
        cost_breakdown=breakdown,
        legs=legs_out,
        days=day_plans,
        feedback=feedback,
    )


def generate_itinerary(
    db: Session, req: RecalculateItineraryRequest
) -> GenerateItineraryResponse:
    return recalculate_itinerary(db, req)


def parse_itinerary_text(text: str) -> dict:
    """Parse a free-text trip description into structured parameters via Gemini."""
    try:
        from app.services.llm_prompt_parser import extract_user_profile
        result = extract_user_profile([{"role": "user", "content": text}], {})
        p = result.profile
        return {
            "days": p.days or 3,
            "budget_lkr": p.budget_lkr or 50_000.0,
            "group_size": p.group_size or 1,
            "interests": p.travel_interests or [],
            "start_location": p.start_location or "Colombo",
        }
    except Exception:
        return {
            "days": 3,
            "budget_lkr": 50_000.0,
            "group_size": 1,
            "interests": [],
            "start_location": "Colombo",
        }
