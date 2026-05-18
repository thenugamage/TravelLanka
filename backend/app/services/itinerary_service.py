from __future__ import annotations

import concurrent.futures
import difflib
import json
import logging
import math
from typing import Dict, List, Optional, Set, Tuple

import requests
from sqlalchemy.orm import Session

from app.core.config import (
    FOOD_BUDGET_BUDGET_LKR,
    FOOD_BUDGET_LUXURY_LKR,
    FOOD_BUDGET_MID_LKR,
    FUEL_EFFICIENCY_KM_PER_LITRE,
    FUEL_PRICE_LKR_PER_LITRE,
    GOOGLE_MAP_BACKEND_KEY,
    RENTAL_CAR_PER_DAY_LKR,
    RENTAL_SCOOTER_PER_DAY_LKR,
    RENTAL_TUK_PER_DAY_LKR,
    RENTAL_VAN_PER_DAY_LKR,
)
from app.services.stayeasy_client import StayEasyCache, fetch_all_hotels, pick_best
from app.core.mvp import get_mvp_ids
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
from app.services.transport_graph import complete_transport_graph, is_reachable, load_transport_graph

logger = logging.getLogger(__name__)

MAX_TRAVEL_HOURS_PER_DAY = 5.5
MIN_SURVIVAL_COST_PER_DAY_PER_PERSON_LKR = 1500.0

# ── Transport pricing by mode ─────────────────────────────────────────────────
# Realistic Sri Lanka rates (LKR per km)
_TRANSPORT_RATE: Dict[str, float] = {
    "bus":              12.0,   # intercity express bus
    "train":             8.0,   # railway (cheapest, limited routes)
    "tuk":              65.0,   # tuk-tuk (short local hops)
    "tuk_tuk":          65.0,
    "ridehail":         55.0,   # PickMe / Uber
    "private":          45.0,   # private car (fuel + wear: ~340 LKR/L petrol, 12 km/L ≈ 28 + 17 LKR/km)
    "private transfer": 40.0,   # hired van/car transfer
}
_TRANSPORT_MIN: Dict[str, float] = {
    "bus":              150.0,
    "train":            100.0,
    "tuk":              200.0,
    "tuk_tuk":          200.0,
    "ridehail":         350.0,
    "private":          600.0,
    "private transfer": 800.0,
}

# Fuel price read from config (env var FUEL_PRICE_LKR_PER_LITRE / FUEL_EFFICIENCY_KM_PER_LITRE)

_PRIVATE_KEYWORDS = {"private", "car", "van", "vehicle", "own", "hire", "rental"}

# Maps user food preferences (lowercase) to destination tag keywords.
# Used to influence destination scoring so food-relevant places rank higher.
_FOOD_TO_TAG_MAP: Dict[str, List[str]] = {
    "seafood":         ["beach", "food", "fishing"],
    "rice & curry":    ["food", "culture"],
    "rice and curry":  ["food", "culture"],
    "street food":     ["food", "city", "culture"],
    "vegetarian":      ["food", "temple", "culture"],
    "vegan":           ["food", "nature"],
    "kottu":           ["food", "city"],
    "hoppers":         ["food", "culture"],
    "fine dining":     ["food", "city"],
    "local sweets":    ["food", "culture"],
    "tea":             ["tea", "nature", "food"],
    "spicy":           ["food", "culture"],
    "curry":           ["food", "culture"],
}

# Attraction name keywords that signal food-adjacent experiences.
# A modest score boost encourages e.g. spice gardens, tea factories, markets.
_FOOD_ATTRACTION_KEYWORDS = {
    "spice", "spices", "tea", "plantation", "market", "bazaar",
    "cooking", "cuisine", "food", "cinnamon", "pepper", "nutmeg",
    "herb", "garden", "factory",
}

# Rental options built from config so rates can be updated via .env without code changes
def _build_rental_options():
    return [
        {"vehicle_type": "Car (with driver)",    "price_per_day_lkr": RENTAL_CAR_PER_DAY_LKR,     "notes": "AC sedan, driver included, fuel extra"},
        {"vehicle_type": "Van / Minibus",        "price_per_day_lkr": RENTAL_VAN_PER_DAY_LKR,     "notes": "Seats 8-12, driver included, fuel extra"},
        {"vehicle_type": "Scooter (self-drive)", "price_per_day_lkr": RENTAL_SCOOTER_PER_DAY_LKR, "notes": "125cc, valid licence required, fuel extra"},
        {"vehicle_type": "Tuk-tuk (hired)",      "price_per_day_lkr": RENTAL_TUK_PER_DAY_LKR,     "notes": "Driver included, ideal for short trips"},
    ]


def _food_rate_per_person_per_day(accommodation_type: Optional[str]) -> float:
    """Returns realistic daily food budget per person based on accommodation tier."""
    t = (accommodation_type or "").lower()
    if any(w in t for w in ("luxury", "resort", "5 star", "boutique")):
        return FOOD_BUDGET_LUXURY_LKR
    if any(w in t for w in ("budget", "hostel", "cheap", "backpacker", "dorm")):
        return FOOD_BUDGET_BUDGET_LKR
    return FOOD_BUDGET_MID_LKR


def _is_private_vehicle(transport_preferences: List[str]) -> bool:
    """Returns True if the user's preference implies a private/hired vehicle."""
    joined = " ".join(transport_preferences).lower()
    return any(k in joined for k in _PRIVATE_KEYWORDS)


def _fuel_cost(dist_km: float) -> float:
    """Calculates petrol cost for a given distance using current fuel price."""
    litres = dist_km / FUEL_EFFICIENCY_KM_PER_LITRE
    return round(litres * FUEL_PRICE_LKR_PER_LITRE, 2)


def _transport_cost_by_mode(mode: str, dist_km: float) -> float:
    """Returns realistic LKR cost for the given transport mode and distance."""
    key = mode.lower().strip()
    if key == "private":
        # Use actual fuel formula instead of a flat rate
        return max(_fuel_cost(dist_km), _TRANSPORT_MIN["private"])
    rate = _TRANSPORT_RATE.get(key, 15.0)
    minimum = _TRANSPORT_MIN.get(key, 150.0)
    return max(dist_km * rate, minimum)


# ── Destination lookup ────────────────────────────────────────────────────────

# Maps UI region names (lowercase) to the primary DB destination city
_REGION_ALIASES: Dict[str, str] = {
    "hill country":        "Kandy",
    "cultural triangle":   "Sigiriya",
    "south coast":         "Galle",
    "east coast":          "Trincomalee",
    "north sri lanka":     "Jaffna",
    "west coast":          "Colombo",
    "wildlife zones":      "Yala",
    "highlands & peaks":   "Adams Peak",
    "highlands and peaks": "Adams Peak",
}


def _get_mvp_destination(
    db: Session, name: str, allowed_ids: Set[int]
) -> Optional[Destination]:
    """Finds a destination by name (exact ilike match, then fuzzy fallback)."""
    resolved = _REGION_ALIASES.get(name.lower().strip(), name)

    d = db.query(Destination).filter(Destination.name.ilike(f"%{resolved}%")).first()
    if d:
        return d if d.id in allowed_ids else None

    all_dests = db.query(Destination).all()
    matches = difflib.get_close_matches(
        resolved, [dest.name for dest in all_dests], n=1, cutoff=0.65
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
        candidates = [c for c in stayeasy_cache.get(dest_name.lower(), [])
                      if not _is_bad_hotel(c.name or "")]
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
    candidates_db = [h for h in db.query(Hotel).filter(Hotel.destination_id == dest_id).all()
                     if not _is_bad_hotel(h.name or "")]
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


# Name substrings that indicate a business, not a visitable attraction.
_ATTRACTION_NAME_BLOCKLIST = {
    "travel agency", "travel agent", "tours & travels", "travels & tours",
    "tour operator", "tours and travels", "leisure travels",
    "real estate", "insurance", "bank", "atm",
    "supermarket", "grocery", "pharmacy", "hospital", "clinic", "dispensary",
    "car rental", "car hire", "vehicle rental",
    "police station", "post office", "government office",
    "funeral", "mortuary",
    "laundry", "dry clean",
    "philatelic", "lottery", "visa service", "money exchange",
    "taxi", "cab service", "ticketing office",
    "casino", "nightclub",
}

# Name substrings that indicate a non-accommodation business listed as a hotel.
_HOTEL_NAME_BLOCKLIST = {
    "taxi", "cab service", "travel agency", "tours & travels", "travels & tours",
    "tour operator", "vehicle rental", "car rental", "car hire",
}


def _is_bad_attraction(name: str) -> bool:
    n = name.lower()
    return any(kw in n for kw in _ATTRACTION_NAME_BLOCKLIST)


def _is_bad_hotel(name: str) -> bool:
    n = name.lower()
    return any(kw in n for kw in _HOTEL_NAME_BLOCKLIST)


def _select_attractions(
    db: Session,
    dest_id: int,
    interests: List[str],
    count: int = 4,
    used_ids: Optional[Set[int]] = None,
    food_preferences: Optional[List[str]] = None,
) -> List[AttractionItem]:
    atts = db.query(Attraction).filter(Attraction.destination_id == dest_id).all()
    if not atts:
        return []

    # Drop permanently-closed places and obvious non-attractions still in the DB
    atts = [
        a for a in atts
        if a.business_status != "CLOSED_PERMANENTLY"
        and not _is_bad_attraction(a.name or "")
    ]

    if used_ids:
        atts = [a for a in atts if a.id not in used_ids]

    has_food_prefs = bool(food_preferences)

    def score(a: Attraction) -> float:
        cat = (a.category or "").lower()
        name = (a.name or "").lower()
        s = float(a.rating or 0)

        # Boost for matching travel interests
        if any(i.lower() in cat for i in interests):
            s += 10.0

        # Boost for food-adjacent attractions when traveller has food preferences
        if has_food_prefs and any(kw in name for kw in _FOOD_ATTRACTION_KEYWORDS):
            s += 3.0

        return s

    atts.sort(key=score, reverse=True)
    return [
        AttractionItem(
            id=a.id,
            name=a.name,
            lat=a.lat,
            lng=a.lng,
            photo_url=a.photo_url,
            category=a.category,
            entry_fee_lkr=a.entry_fee_lkr,
            opening_hours=json.loads(a.opening_hours_text) if a.opening_hours_text else None,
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
    db: Session,
    allowed_ids: Set[int],
    interests: List[str],
    food_preferences: Optional[List[str]] = None,
) -> Dict[int, int]:
    """Interest tag-match count per destination, used to order CSP candidates."""
    # Expand food preferences into tag keywords and merge with user interests
    effective = list(interests)
    for fp in (food_preferences or []):
        effective.extend(_FOOD_TO_TAG_MAP.get(fp.lower(), ["food"]))
    if not effective:
        return {d: 0 for d in allowed_ids}
    dests = (
        db.query(Destination).filter(Destination.id.in_(list(allowed_ids))).all()
    )
    return {
        d.id: sum(1 for w in effective if w.lower() in (d.tags or "").lower())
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
    allowed_ids = get_mvp_ids(db)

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

    # 3. Pre-load destination data (needed for graph completion, StayEasy, and day builder)
    all_dests = (
        db.query(Destination).filter(Destination.id.in_(list(allowed_ids))).all()
    )
    id_to_dest: Dict[int, Destination] = {d.id: d for d in all_dests}
    id_to_name: Dict[int, str] = {d.id: d.name for d in all_dests}
    dest_coords: Dict[int, Tuple[float, float]] = {
        d.id: (d.lat, d.lng) for d in all_dests if d.lat and d.lng
    }

    # 4. Complete the sparse graph — adds virtual bus edges for disconnected pairs
    #    whose estimated road time is ≤ 5.5 h. DB edges are never overwritten.
    edges = complete_transport_graph(edges, dest_coords)

    # 5. If end_id is still not reachable after graph completion (extreme edge case),
    #    inject a direct private-transfer edge using real distance data.
    if not is_reachable(edges, start_obj.id, end_obj.id):
        est_hours, dist_km = _get_driving_info(
            start_obj.lat, start_obj.lng, end_obj.lat, end_obj.lng
        )
        if est_hours > MAX_TRAVEL_HOURS_PER_DAY * 3:
            raise RoutingError(
                f"No feasible route from {start_obj.name} to {end_obj.name}. "
                f"The estimated driving time alone is ~{est_hours:.0f} h. "
                "Tip: You can use PickMe (pickme.lk) or Uber for flexible private transfers — "
                "ideal when public transport doesn't cover the route directly."
            )
        est_cost = _transport_cost_by_mode("private transfer", dist_km)
        edges[start_obj.id].append(
            (end_obj.id, "private transfer", est_hours, est_cost)
        )
        edges[end_obj.id].append(
            (start_obj.id, "private transfer", est_hours, est_cost)
        )

    # 6. Fetch all StayEasy hotel data in a single HTTP call (falls back to {} on failure)
    stayeasy_cache = fetch_all_hotels()

    # 7. Pre-load domain data for the CSP (hotel costs from StayEasy cache or DB)
    hotel_costs = _load_hotel_costs(db, allowed_ids, req.accommodation_type, id_to_name, stayeasy_cache)
    interest_scores = _load_interest_scores(db, allowed_ids, req.interests, req.food_preferences)

    already_at_start = bool(getattr(req, "already_at_start", False))

    # ── Phase 1 Fix: return trip pre-estimation ────────────────────────────────
    # Pre-estimate the return journey cost so the CSP doesn't over-spend.
    include_return = getattr(req, "return_to_start", True) is not False
    return_cost_estimate = 0.0
    if include_return and start_obj.id != end_obj.id:
        _, return_dist_km = _get_driving_info(
            end_obj.lat, end_obj.lng, start_obj.lat, start_obj.lng
        )
        # Default return transport: bus (cheapest option)
        return_cost_estimate = _transport_cost_by_mode("bus", return_dist_km)

    # Effective budget for the CSP = total budget minus reserved return cost
    effective_budget = req.budget_lkr - return_cost_estimate

    # 7. Run the Constraint Satisfaction solver
    csp = ItineraryCPS(
        days=req.days,
        budget_lkr=effective_budget,
        group_size=req.group_size,
        start_id=start_obj.id,
        end_id=end_obj.id,
        allowed_ids=allowed_ids,
        edges=edges,
        hotel_costs=hotel_costs,
        interest_scores=interest_scores,
        already_at_start=already_at_start,
    )
    dest_ids, csp_legs = csp.solve()

    # 8. Aggregate fixed costs
    transport_cost = sum(
        leg.cost_lkr for leg in csp_legs if leg.transport_type != "stay"
    )
    # Per-day hotel sum: Day 1 (index 0) is free when already_at_start.
    # We enumerate dest_ids (not use the hotel_costs dict directly) so that
    # any later return to the start city is correctly charged at full price.
    total_hotel_cost = sum(
        hotel_costs.get(did, 5000.0)
        for i, did in enumerate(dest_ids)
        if not (i == 0 and already_at_start)
    )
    # 8b. Real food cost — rate per person per day based on accommodation tier
    food_rate = _food_rate_per_person_per_day(req.accommodation_type)
    food_per_person_per_day = food_rate
    food_total = food_rate * req.days * req.group_size

    # Validate: after hotels + transport, is there at least enough for minimum food?
    minimum_food = MIN_SURVIVAL_COST_PER_DAY_PER_PERSON_LKR * req.days * req.group_size
    available_after_fixed = effective_budget - (transport_cost + total_hotel_cost)
    if available_after_fixed < minimum_food:
        raise BudgetViolationError(
            f"After hotels ({total_hotel_cost:,.0f} LKR) and transport "
            f"({transport_cost:,.0f} LKR), only "
            f"{max(available_after_fixed, 0):,.0f} LKR remains — less than the "
            f"minimum {minimum_food:,.0f} LKR needed for food over {req.days} days. "
            "Try increasing your budget or reducing the number of days."
        )

    # 9. Build transport legs for the response (skip "stay" legs)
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

    # 10. Build per-day plans — accumulate real entry fees as we go
    day_plans: List[ItineraryDay] = []
    used_att_ids: dict[int, set[int]] = {}
    activities_total = 0.0

    for day_num, dest_id in enumerate(dest_ids, start=1):
        dest = id_to_dest.get(dest_id)
        # Skip hotel on Day 1 if user is already at the starting location
        if day_num == 1 and already_at_start:
            hotel = None
            hotel_today = 0.0
        else:
            hotel = _select_hotel(db, dest_id, req.accommodation_type, dest.name if dest else None, stayeasy_cache) if dest else None
            hotel_today = hotel_costs.get(dest_id, 5000.0)

        already_used = used_att_ids.get(dest_id, set())
        all_atts = _select_attractions(db, dest_id, req.interests, used_ids=already_used, food_preferences=req.food_preferences) if dest else []
        used_att_ids.setdefault(dest_id, set()).update(a.id for a in all_atts)

        # Real entry fees for this day × group size
        day_entry_fees = sum(
            (a.entry_fee_lkr or 0.0) for a in all_atts
        ) * req.group_size
        activities_total += day_entry_fees

        food_today = food_per_person_per_day * req.group_size

        day_plans.append(
            ItineraryDay(
                day=day_num,
                base=dest.name if dest else f"Destination {dest_id}",
                base_lat=dest.lat if dest else None,
                base_lng=dest.lng if dest else None,
                photo_url=dest.photo_url if dest else None,
                hotel=hotel,
                morning=all_atts[:2],
                afternoon=all_atts[2:4],
                evening="Explore local food and evening atmosphere.",
                day_cost_lkr=round(hotel_today + food_today + day_entry_fees, 2),
            )
        )

    # 11. Phase 1 Fix: Return trip leg
    return_leg: Optional[ItineraryLeg] = None
    actual_return_cost = 0.0
    if include_return and start_obj.id != end_obj.id:
        return_hours, return_dist = _get_driving_info(
            end_obj.lat, end_obj.lng, start_obj.lat, start_obj.lng
        )
        # Determine best return mode from transport preferences
        prefs = [p.lower() for p in (getattr(req, "transport_preferences", None) or [])]
        if any("train" in p for p in prefs):
            return_mode = "train"
        elif any("private" in p or "car" in p for p in prefs):
            return_mode = "private"
        else:
            return_mode = "bus"
        actual_return_cost = _transport_cost_by_mode(return_mode, return_dist)
        return_leg = ItineraryLeg(
            from_place=end_obj.name,
            to_place=start_obj.name,
            transport_type=return_mode,
            duration_hours=return_hours,
            cost_lkr=actual_return_cost,
        )

    # ── Private vehicle fuel cost ─────────────────────────────────────────────
    use_private = _is_private_vehicle(getattr(req, "transport_preferences", None) or [])
    total_route_km = 0.0
    if use_private:
        for leg in csp_legs:
            if leg.transport_type == "stay":
                continue
            from_coords = dest_coords.get(leg.from_id)
            to_coords   = dest_coords.get(leg.to_id)
            if from_coords and to_coords:
                # Haversine straight-line × 1.3 road-factor matches how the
                # transport graph itself estimates distances.
                straight_km = _haversine(from_coords[0], from_coords[1], to_coords[0], to_coords[1])
                total_route_km += straight_km * 1.3
            else:
                # Coords missing (shouldn't happen for MVP destinations) — fall back.
                total_route_km += leg.duration_hours * 60.0
        if include_return and actual_return_cost > 0:
            _, return_km = _get_driving_info(end_obj.lat, end_obj.lng, start_obj.lat, start_obj.lng)
            total_route_km += return_km
    fuel_cost_total = _fuel_cost(total_route_km) if use_private else 0.0

    # Real total: sum of every itemised cost — never inflated to consume the full budget
    final_total = (
        total_hotel_cost
        + transport_cost
        + food_total
        + activities_total
        + actual_return_cost
        + fuel_cost_total
    )

    breakdown = CostBreakdown(
        hotel_lkr=total_hotel_cost,
        food_lkr=food_total,
        activities_lkr=activities_total,
        transport_lkr=transport_cost,
        return_transport_lkr=actual_return_cost,
        fuel_cost_lkr=fuel_cost_total,
        total_lkr=final_total,
    )

    # 12. Generate Gemini feedback summary
    place_names = [
        id_to_dest[did].name for did in dict.fromkeys(dest_ids) if did in id_to_dest
    ]

    # 13. Run all Gemini enrichment calls concurrently to stay well under the HTTP timeout.
    try:
        from app.services.llm_prompt_parser import (
            generate_trip_guidance, generate_food_tips, generate_daily_schedules
        )
        from app.schemas.itinerary import TimeSlot

        legs_dicts = [l.model_dump() for l in legs_out]
        days_dicts = [
            {
                "base": dp.base,
                "hotel": dp.hotel.model_dump() if dp.hotel else None,
                "morning": [a.model_dump() for a in dp.morning],
                "afternoon": [a.model_dump() for a in dp.afternoon],
            }
            for dp in day_plans
        ]
        unique_dest_names = list(dict.fromkeys(
            id_to_dest[did].name for did in dest_ids if did in id_to_dest
        ))
        transport_prefs = getattr(req, "transport_preferences", None) or []

        with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
            f_feedback  = pool.submit(_generate_feedback, place_names, req.days, final_total, req.budget_lkr, req.accommodation_type, req.group_size)
            f_guidance  = pool.submit(generate_trip_guidance, days_dicts, legs_dicts, start_obj.name, already_at_start, transport_prefs)
            f_food      = pool.submit(generate_food_tips, unique_dest_names, req.budget_lkr, req.group_size, req.food_preferences)
            f_schedules = pool.submit(generate_daily_schedules, days_dicts, legs_dicts, already_at_start)
            feedback    = f_feedback.result()
            guidances   = f_guidance.result()
            food_tip_list = f_food.result()
            schedules   = f_schedules.result()

        dest_food_map = dict(zip(unique_dest_names, food_tip_list))

        for i, dp in enumerate(day_plans):
            dp.guidance = guidances[i] if i < len(guidances) else None
            dp.food_tips = dest_food_map.get(dp.base)
            raw_slots = schedules[i] if i < len(schedules) else []
            if raw_slots:
                dp.schedule = [
                    TimeSlot(
                        time=s.get("time", ""),
                        activity=s.get("activity", ""),
                        duration=s.get("duration", ""),
                        notes=s.get("notes"),
                    )
                    for s in raw_slots if isinstance(s, dict)
                ]
    except Exception:
        logger.warning("Gemini enrichment failed — skipping", exc_info=True)
        pct = round((final_total / req.budget_lkr) * 100) if req.budget_lkr > 0 else 0
        feedback = (
            f"Your {req.days}-day itinerary visits {', '.join(place_names)}. "
            f"Total: LKR {final_total:,.0f} ({pct}% of budget used)."
        )

    # Build rental options from config-driven rates
    from app.schemas.itinerary import RentalOption
    rental_options = [
        RentalOption(
            vehicle_type=r["vehicle_type"],
            price_per_day_lkr=r["price_per_day_lkr"],
            total_lkr=round(r["price_per_day_lkr"] * req.days, 2),
            notes=r["notes"],
        )
        for r in _build_rental_options()
    ]

    return GenerateItineraryResponse(
        total_cost_lkr=final_total,
        remaining_budget_lkr=req.budget_lkr - final_total,
        cost_breakdown=breakdown,
        legs=legs_out,
        return_leg=return_leg,
        rental_options=rental_options,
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
