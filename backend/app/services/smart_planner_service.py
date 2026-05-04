"""
Smart Day-Out Planner.

Combines real-time Google Places (nearby_service) with live OpenWeather data
to build a weather-aware day plan — no LLM, no fake data.

Decision rules:
  - Rain / thunderstorm / snow → prioritise indoor venues (malls, cafes, museums)
  - Clear / sunny             → prioritise outdoor venues (parks, attractions)
Restaurants are always included alongside the selected places.
All places that don't fit within max_travel_hours are discarded.
"""
from __future__ import annotations

import logging
import math
from dataclasses import dataclass, field
from typing import Dict, List, Optional

from app.services.nearby_service import NearbyPlace, fetch_all_nearby
from app.services.weather_service import get_weather, is_outdoor_friendly

logger = logging.getLogger(__name__)

# Google Places types considered indoor
_INDOOR_TYPES = {
    "shopping_mall", "museum", "movie_theater", "cafe",
    "restaurant", "art_gallery", "library", "aquarium",
}

# Google Places types considered outdoor
_OUTDOOR_TYPES = {
    "tourist_attraction", "park", "natural_feature",
    "amusement_park", "stadium", "campground",
}


@dataclass
class SmartPlanPlace:
    place_id: str
    name: str
    lat: float
    lng: float
    category: str          # "restaurant" | "attraction" | "shopping" | "park" | ...
    rating: Optional[float]
    price_level: Optional[int]
    open_now: Optional[bool]
    photo_url: Optional[str]
    vicinity: Optional[str]
    types: List[str] = field(default_factory=list)


@dataclass
class SmartPlanResult:
    weather: Optional[dict]
    weather_explanation: str
    places_to_visit: List[SmartPlanPlace]
    recommended_restaurants: List[SmartPlanPlace]
    travel_time_minutes: Optional[float]
    total_places: int


# ── helpers ───────────────────────────────────────────────────────────────────

def _haversine_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    R = 6371.0
    phi1, phi2 = math.radians(lat1), math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlambda = math.radians(lng2 - lng1)
    a = math.sin(dphi / 2) ** 2 + math.cos(phi1) * math.cos(phi2) * math.sin(dlambda / 2) ** 2
    return R * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def _is_indoor(p: NearbyPlace) -> bool:
    return bool(set(p.types) & _INDOOR_TYPES)


def _is_outdoor(p: NearbyPlace) -> bool:
    return bool(set(p.types) & _OUTDOOR_TYPES)


def _estimated_minutes(stops: List[NearbyPlace], origin_lat: float, origin_lng: float) -> float:
    """
    Rough travel estimate: 40 km/h average city speed + 30 min per stop.
    Used only for budget-fitting — the /trip-distance endpoint gives exact values.
    """
    total = 0.0
    prev_lat, prev_lng = origin_lat, origin_lng
    for p in stops:
        dist_km = _haversine_km(prev_lat, prev_lng, p.lat, p.lng)
        total += (dist_km / 40) * 60 + 30   # travel + dwell
        prev_lat, prev_lng = p.lat, p.lng
    return round(total, 1)


def _to_plan_place(p: NearbyPlace, category: str) -> SmartPlanPlace:
    return SmartPlanPlace(
        place_id=p.place_id,
        name=p.name,
        lat=p.lat,
        lng=p.lng,
        category=category,
        rating=p.rating,
        price_level=p.price_level,
        open_now=p.open_now,
        photo_url=p.photo_url,
        vicinity=p.vicinity,
        types=p.types,
    )


# ── public API ────────────────────────────────────────────────────────────────

def plan_smart_dayout(
    lat: float,
    lng: float,
    max_travel_hours: float = 3.0,
) -> SmartPlanResult:
    """
    Build a weather-aware day plan from live Google Places + OpenWeather data.

    1. Fetch weather at (lat, lng).
    2. Fetch all nearby categories.
    3. Apply weather-based prioritisation.
    4. Select places that fit within max_travel_hours.
    5. Always attach up to 5 nearby restaurants.
    """
    weather = get_weather(lat, lng)
    outdoor_ok = is_outdoor_friendly(weather)

    all_nearby: Dict = fetch_all_nearby(lat, lng, radius=5000, min_rating=4.0)

    restaurants = all_nearby.get("restaurants", [])[:5]
    attractions = all_nearby.get("attractions", [])
    parks = all_nearby.get("parks", [])
    shopping = all_nearby.get("shopping", [])

    # ── weather-based candidate selection ─────────────────────────────────────
    if outdoor_ok:
        condition = (weather or {}).get("condition", "Clear")
        candidates = attractions + parks
        explanation = (
            f"{condition} conditions — outdoor attractions and parks prioritised."
        )
    else:
        condition = (weather or {}).get("condition", "Rain")
        # indoor: malls first, then any attractions that are museums/galleries
        indoor_attractions = [p for p in attractions if _is_indoor(p)]
        candidates = shopping + indoor_attractions
        if not candidates:
            candidates = shopping + attractions  # fallback
        explanation = (
            f"{condition} expected — indoor venues (malls, covered attractions) prioritised."
        )

    # ── fit places within time budget ─────────────────────────────────────────
    budget_minutes = max_travel_hours * 60
    selected: List[NearbyPlace] = []

    for place in candidates:
        if _estimated_minutes(selected + [place], lat, lng) <= budget_minutes:
            selected.append(place)
        if len(selected) >= 5:
            break

    travel_minutes = _estimated_minutes(selected, lat, lng) if selected else None

    # ── determine category labels for each selected place ─────────────────────
    def _category(p: NearbyPlace) -> str:
        if _is_indoor(p) and not _is_outdoor(p):
            return "indoor"
        if _is_outdoor(p):
            return "outdoor"
        return "attraction"

    return SmartPlanResult(
        weather=weather,
        weather_explanation=explanation,
        places_to_visit=[_to_plan_place(p, _category(p)) for p in selected],
        recommended_restaurants=[_to_plan_place(r, "restaurant") for r in restaurants],
        travel_time_minutes=travel_minutes,
        total_places=len(selected),
    )
