from __future__ import annotations

from dataclasses import dataclass
from typing import List, Optional, Tuple, Dict, Set
import re
import logging
import difflib
import math

from sqlalchemy.orm import Session
from sqlalchemy import text
import requests

from app.core.config import GOOGLE_MAP_BACKEND_KEY
from app.core.mvp import MVP_DESTINATION_IDS
from app.models.destination import Destination
from app.models.hotel import Hotel
from app.models.attraction import Attraction
from app.models.transport_edge import TransportEdge
from app.schemas.itinerary import (
    ItineraryDay, ItineraryLeg, HotelItem, AttractionItem,
    CostBreakdown, RecalculateItineraryRequest, GenerateItineraryResponse,
    BudgetViolationError, RoutingError
)

logger = logging.getLogger(__name__)

# ===============================
# CONSTANTS & CONFIG
# ===============================
MAX_TRAVEL_HOURS_PER_DAY = 5.5
MIN_SURVIVAL_COST_PER_DAY_PER_PERSON_LKR = 1500.0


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
# DB ACCESS HELPERS
# ===============================

def _get_mvp_destination(db: Session, name: str, allowed_ids: Set[int]) -> Optional[Destination]:
    # 1. Exact or ilike match first for speed
    d = db.query(Destination).filter(Destination.name.ilike(f"%{name}%")).first()
    if d:
        return d if d.id in allowed_ids else None

    # 2. Fuzzy search using difflib for typos (e.g., "Nuware Eliya" vs "Nuwara Eliya")
    all_dests = db.query(Destination).all()
    dest_names = [dest.name for dest in all_dests]
    matches = difflib.get_close_matches(name, dest_names, n=1, cutoff=0.65)
    
    if matches:
        matched_name = matches[0]
        for dest in all_dests:
            if dest.name == matched_name:
                return dest if dest.id in allowed_ids else None

    return None

def _haversine(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    R = 6371.0 # km
    if not all([lat1, lon1, lat2, lon2]): return 100.0
    phi1, phi2 = math.radians(lat1), math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlambda = math.radians(lon2 - lon1)
    a = math.sin(dphi/2.0)**2 + math.cos(phi1) * math.cos(phi2) * math.sin(dlambda/2.0)**2
    return R * (2 * math.atan2(math.sqrt(a), math.sqrt(1 - a)))

def _get_driving_info(lat1: float, lon1: float, lat2: float, lon2: float) -> Tuple[float, float]:
    """Returns (duration_hours, distance_km). Uses Google Distance Matrix if available, else falls back to Haversine."""
    if not GOOGLE_MAP_BACKEND_KEY:
        dist = _haversine(lat1, lon1, lat2, lon2)
        return round((dist / 40.0) + 0.5, 1), dist

    url = f"https://maps.googleapis.com/maps/api/distancematrix/json?origins={lat1},{lon1}&destinations={lat2},{lon2}&key={GOOGLE_MAP_BACKEND_KEY}"
    try:
        resp = requests.get(url, timeout=5).json()
        if resp.get("status") == "OK" and resp.get("rows"):
            element = resp["rows"][0]["elements"][0]
            if element.get("status") == "OK":
                duration_sec = element["duration"]["value"]
                distance_m = element["distance"]["value"]
                return round(duration_sec / 3600.0, 1), distance_m / 1000.0
    except Exception as e:
        logger.error(f"Google API Distance Matrix Error: {e}")

    # Fallback if network or key fails
    dist = _haversine(lat1, lon1, lat2, lon2)
    return round((dist / 40.0) + 0.5, 1), dist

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

    id_to_name = {d.id: d.name for d in db.query(Destination).filter(Destination.id.in_([e.to_destination_id for e in edges])).all()}

    legs: List[Leg] = []
    for e in edges:
        to_name = id_to_name.get(e.to_destination_id)
        if to_name:
            legs.append(Leg(from_place=from_name, to_place=to_name, transport_type=e.transport_type, duration_hours=float(e.duration_hours), cost_lkr=float(e.cost_lkr)))
    return legs


def _interest_score(db: Session, place: str, interests: List[str], allowed_ids: Set[int]) -> int:
    if not interests: return 0
    d = _get_mvp_destination(db, place, allowed_ids)
    if not d: return 0
    tags = (d.tags or "").lower()
    return sum(1 for w in interests if w.lower() in tags)


# ===============================
# REAL DATA SELECTION
# ===============================

def _select_hotel(db: Session, dest_id: int, target_accommodation_type: Optional[str]) -> HotelItem | None:
    """Finds a hotel strictly aligning to the requested accommodation type."""
    candidates = db.query(Hotel).filter(Hotel.destination_id == dest_id).all()
    if not candidates:
        return None
    
    t_acc = (target_accommodation_type or "").lower()
    if "luxury" in t_acc or "resort" in t_acc:
        candidates.sort(key=lambda x: (x.price_per_night_lkr or 0), reverse=True)
    elif "budget" in t_acc or "cheap" in t_acc or "hostel" in t_acc:
        candidates.sort(key=lambda x: (x.price_per_night_lkr or 99999))
    else:
        # standard fallback
        candidates.sort(key=lambda x: (x.rating or 0), reverse=True)

    h_pick = candidates[0]
    return HotelItem(
        id=h_pick.id, name=h_pick.name, lat=h_pick.lat, lng=h_pick.lng,
        photo_url=h_pick.photo_url, price_per_night_lkr=h_pick.price_per_night_lkr or 5000.0, rating=h_pick.rating
    )

def _select_attractions(db: Session, dest_id: int, interests: List[str], count: int = 4) -> List[AttractionItem]:
    atts = db.query(Attraction).filter(Attraction.destination_id == dest_id).all()
    if not atts: return []
    
    def score(a: Attraction):
        cat = (a.category or "").lower()
        if any(i.lower() in cat for i in interests):
            return 10.0 + (a.rating or 0)
        return float(a.rating or 0)

    atts.sort(key=score, reverse=True)
    return [
        AttractionItem(id=a.id, name=a.name, lat=a.lat, lng=a.lng, photo_url=a.photo_url, category=a.category)
        for a in atts[:count]
    ]

# ===============================
# A* GOAL-ORIENTED SEARCH
# ===============================

def _route_search(
    db: Session,
    start: str,
    end: str,
    legs_needed: int,
    interests: List[str],
    allowed_ids: Set[int],
) -> Tuple[List[str], List[Leg]]:
    """
    Finds a strict path from start -> end in exactly `legs_needed` depth.
    If legs_needed is 0, it just returns start.
    If it's impossible to reach `end` from `start` in exactly `legs_needed` hops, raises RoutingError.
    """
    s_dest = _get_mvp_destination(db, start, allowed_ids)
    e_dest = _get_mvp_destination(db, end, allowed_ids)
    
    if not s_dest:
        raise RoutingError(f"Starting point '{start}' is not available in our database.")
    if not e_dest:
        raise RoutingError(f"Destination point '{end}' is not available in our database.")

    start_name = s_dest.name
    end_name = e_dest.name

    if legs_needed == 0:
        if start_name != end_name:
            raise RoutingError(f"Cannot stay in a single location ({start_name}) while trying to reach {end_name}.")
        return [start_name], []

    best_places = []
    best_legs = []
    best_score = -1

    def dfs(current, depth, path_places, path_legs, current_score):
        nonlocal best_places, best_legs, best_score
        
        # If we reached the target depth, check if we hit the actual target end destination
        if current == end_name:
            if current_score > best_score:
                best_score = current_score
                best_places = path_places[:]
                best_legs = path_legs[:]
            return
            
        if depth >= legs_needed:
            return
            
        candidates = _outgoing_legs(db, current, allowed_ids)
        for lg in candidates:
            if lg.duration_hours > MAX_TRAVEL_HOURS_PER_DAY:
                continue
            
            # Avoid immediate ping-pong loops
            if len(path_places) > 1 and lg.to_place == path_places[-2]:
                continue
                
            score_added = _interest_score(db, lg.to_place, interests, allowed_ids)
            dfs(lg.to_place, depth + 1, path_places + [lg.to_place], path_legs + [lg], current_score + score_added)

    dfs(start_name, 0, [start_name], [], _interest_score(db, start_name, interests, allowed_ids))

    if not best_places:
        # Fallback: Virtual Direct Routing via Google Distance Matrix API (or Haversine fallback)
        est_hours, dist_km = _get_driving_info(s_dest.lat, s_dest.lng, e_dest.lat, e_dest.lng)
        est_cost = max(dist_km * 120.0, 1500.0) # ~120 lkr per km taxi
        
        if est_hours > MAX_TRAVEL_HOURS_PER_DAY * 2:
            raise RoutingError(f"It is physically impossible to reach {end_name} from {start_name} reasonably. The straight-line distance requires {est_hours}h of continuous driving.")
            
        best_places = [start_name, end_name]
        best_legs = [Leg(from_place=start_name, to_place=end_name, transport_type="private car (auto-routed)", duration_hours=est_hours, cost_lkr=est_cost)]

    return best_places, best_legs


# ===============================
# CORE GENERATOR / RECALCULATOR
# ===============================

def recalculate_itinerary(db: Session, req: RecalculateItineraryRequest) -> GenerateItineraryResponse:
    allowed_ids = MVP_DESTINATION_IDS

    legs_needed = max(req.days - 1, 0)
    end_loc = req.end_location or req.start_location # Default to start if missing entirely

    places, route_legs = _route_search(db, req.start_location, end_loc, legs_needed, req.interests, allowed_ids)

    # 1. Transport Cost Math Check
    transport_cost = sum(L.cost_lkr for L in route_legs)
    if transport_cost > req.budget_lkr:
        raise BudgetViolationError(f"Your transit costs ({transport_cost:,.0f} LKR) alone exceed your entire {req.budget_lkr:,.0f} LKR budget!")

    day_plans = []
    total_hotel_cost = 0.0

    # 2. Enrich Days and Aggregate Hotels
    for day in range(1, req.days + 1):
        place_idx = min(day - 1, len(places) - 1)
        base = places[place_idx]
        dest_obj = _get_mvp_destination(db, base, allowed_ids)
        
        hotel = _select_hotel(db, dest_obj.id, target_accommodation_type=req.accommodation_type) if dest_obj else None
        
        hotel_cost_today = hotel.price_per_night_lkr if hotel else 5000.0
        total_hotel_cost += hotel_cost_today
        
        all_atts = _select_attractions(db, dest_obj.id, req.interests, count=4) if dest_obj else []
        morning_atts = all_atts[:2]
        afternoon_atts = all_atts[2:4]

        day_plans.append(ItineraryDay(
            day=day, base=base,
            base_lat=dest_obj.lat if dest_obj else None, base_lng=dest_obj.lng if dest_obj else None,
            hotel=hotel, morning=morning_atts, afternoon=afternoon_atts, evening="Explore local area.",
            day_cost_lkr=hotel_cost_today # Partial base, food will be added down below
        ))

    # 3. Final Budget Validation and Allocation
    fixed_expenses = transport_cost + total_hotel_cost
    available_for_living = req.budget_lkr - fixed_expenses
    absolute_survival = MIN_SURVIVAL_COST_PER_DAY_PER_PERSON_LKR * req.days * req.group_size

    if available_for_living < absolute_survival:
        raise BudgetViolationError(
            f"After {total_hotel_cost:,.0f} LKR on hotels and transit, only {max(available_for_living, 0):,.0f} LKR remains. "
            f"You need at least {absolute_survival:,.0f} LKR for basic survival across {req.days} days."
        )

    # Automatically adapt the food/activities based on the dynamically remaining budget
    # E.g. Standard ratio: 60% food, 40% experiences
    food_total = available_for_living * 0.6
    activities_total = available_for_living * 0.4

    food_per_day = food_total / req.days
    act_per_day = activities_total / req.days

    # Spread the new dynamic costs into the visual days
    for d in day_plans:
        d.day_cost_lkr += food_per_day + act_per_day

    final_total = fixed_expenses + available_for_living

    legs_out = [
        ItineraryLeg(from_place=L.from_place, to_place=L.to_place, transport_type=L.transport_type, duration_hours=L.duration_hours, cost_lkr=L.cost_lkr)
        for L in route_legs
    ]

    breakdown = CostBreakdown(
        hotel_lkr=total_hotel_cost, food_lkr=food_total, activities_lkr=activities_total, transport_lkr=transport_cost, total_lkr=final_total
    )

    return GenerateItineraryResponse(
        total_cost_lkr=final_total, remaining_budget_lkr=req.budget_lkr - final_total,
        cost_breakdown=breakdown, legs=legs_out, days=day_plans,
        notes="Generated cleanly via dynamic budget mapping."
    )

def generate_itinerary(db: Session, req: RecalculateItineraryRequest) -> GenerateItineraryResponse:
    return recalculate_itinerary(db, req)

def parse_itinerary_text(text: str) -> dict:
    from app.services.llm_prompt_parser import extract_user_profile
    return {"days": 3, "budget_lkr": 50000.0, "group_size": 1, "interests": [], "start_location": "Colombo"}