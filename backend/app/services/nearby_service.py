"""
Real-time nearby places discovery via Google Places Nearby Search API.

Separate from places_service.py (which enriches static DB records).
This service answers live user-location queries and caches results in
memory to avoid redundant API calls.
"""
from __future__ import annotations

import logging
import time
from dataclasses import dataclass, field
from typing import Dict, List, Optional, Tuple

import requests

from app.core.config import GOOGLE_MAP_BACKEND_KEY

logger = logging.getLogger(__name__)

_BASE = "https://maps.googleapis.com/maps/api/place/nearbysearch/json"
_PHOTO_BASE = "https://maps.googleapis.com/maps/api/place/photo"

# In-memory cache: (lat_r3, lng_r3, type) → (unix_timestamp, raw_results)
_CACHE: Dict[Tuple, Tuple[float, list]] = {}
_CACHE_TTL = 1800  # 30 minutes — places don't move

# Food types to query when the caller wants "all food"
_FOOD_TYPES = ["restaurant", "cafe", "food"]


@dataclass
class NearbyPlace:
    place_id: str
    name: str
    lat: float
    lng: float
    rating: Optional[float] = None
    user_ratings_total: Optional[int] = None
    price_level: Optional[int] = None
    open_now: Optional[bool] = None
    types: List[str] = field(default_factory=list)
    vicinity: Optional[str] = None
    photo_url: Optional[str] = None
    business_status: Optional[str] = None


# ── helpers ───────────────────────────────────────────────────────────────────

def _cache_key(lat: float, lng: float, place_type: str) -> Tuple:
    return (round(lat, 3), round(lng, 3), place_type)


def _photo_url(ref: str) -> str:
    return f"{_PHOTO_BASE}?maxwidth=400&photoreference={ref}&key={GOOGLE_MAP_BACKEND_KEY}"


def _raw_nearby(lat: float, lng: float, place_type: str, radius: int) -> list:
    """Fetch from Google Places API with simple TTL caching."""
    key = _cache_key(lat, lng, place_type)
    entry = _CACHE.get(key)
    if entry and (time.time() - entry[0]) < _CACHE_TTL:
        return entry[1]

    if not GOOGLE_MAP_BACKEND_KEY:
        logger.warning("GOOGLE_MAP_BACKEND_KEY not configured — skipping nearby search")
        return []

    try:
        resp = requests.get(
            _BASE,
            params={
                "location": f"{lat},{lng}",
                "radius": radius,
                "type": place_type,
                "key": GOOGLE_MAP_BACKEND_KEY,
            },
            timeout=10,
        )
        results = resp.json().get("results", [])
        _CACHE[key] = (time.time(), results)
        return results
    except Exception as exc:
        logger.error("Nearby search failed [%s]: %s", place_type, exc)
        return []


def _parse(r: dict) -> Optional[NearbyPlace]:
    loc = r.get("geometry", {}).get("location", {})
    lat, lng = loc.get("lat"), loc.get("lng")
    if lat is None or lng is None:
        return None

    photos = r.get("photos", [])
    p_url = _photo_url(photos[0]["photo_reference"]) if photos else None
    hours = r.get("opening_hours", {})

    return NearbyPlace(
        place_id=r.get("place_id", ""),
        name=r.get("name", ""),
        lat=lat,
        lng=lng,
        rating=r.get("rating"),
        user_ratings_total=r.get("user_ratings_total"),
        price_level=r.get("price_level"),
        open_now=hours.get("open_now"),
        types=r.get("types", []),
        vicinity=r.get("vicinity"),
        photo_url=p_url,
        business_status=r.get("business_status"),
    )


# ── public API ────────────────────────────────────────────────────────────────

# Ordered list of place types tried when detecting "I am at X"
_HERE_TYPE_ORDER = [
    ("lodging",            "hotel"),
    ("restaurant",         "restaurant"),
    ("cafe",               "café"),
    ("tourist_attraction", "attraction"),
    ("museum",             "museum"),
    ("shopping_mall",      "shopping mall"),
    ("bar",                "bar"),
    ("spa",                "spa"),
    ("park",               "park"),
    ("beach",              "beach"),
    ("hospital",           "hospital"),
]

_HERE_RADIUS = 100  # metres — tight enough to mean "physically at this venue"


def fetch_venue_here(lat: float, lng: float) -> Optional[dict]:
    """
    Identify the specific venue the user is physically at by searching a
    very small radius (100 m) around the given coordinates.

    Returns {"name": str, "type": str} or None when no named venue is found.
    The "type" is a human-readable label (e.g. "hotel", "restaurant").
    """
    if not GOOGLE_MAP_BACKEND_KEY:
        return None

    try:
        resp = requests.get(
            _BASE,
            params={
                "location": f"{lat},{lng}",
                "radius": _HERE_RADIUS,
                "key": GOOGLE_MAP_BACKEND_KEY,
            },
            timeout=8,
        )
        results = resp.json().get("results", [])
    except Exception as exc:
        logger.warning("fetch_venue_here failed: %s", exc)
        return None

    if not results:
        return None

    type_map = {pt: label for pt, label in _HERE_TYPE_ORDER}

    for result in results:
        types = result.get("types", [])
        name = result.get("name", "")
        if not name:
            continue
        # Skip generic road / route results
        if any(skip in types for skip in ("route", "street_address", "premise")):
            continue
        # Find the best matching human-readable type label
        type_label: Optional[str] = None
        for pt, label in _HERE_TYPE_ORDER:
            if pt in types:
                type_label = label
                break
        return {"name": name, "type": type_label}

    return None


def fetch_nearby_places(
    lat: float,
    lng: float,
    place_type: str,
    min_rating: float = 4.0,
    limit: int = 10,
    radius: int = 3000,
) -> List[NearbyPlace]:
    """Fetch nearby places of a single type, filtered by rating."""
    raw = _raw_nearby(lat, lng, place_type, radius)
    places: List[NearbyPlace] = []
    for r in raw:
        p = _parse(r)
        if p and (p.rating is None or p.rating >= min_rating):
            places.append(p)
    places.sort(key=lambda p: p.rating or 0.0, reverse=True)
    return places[:limit]


def fetch_all_nearby(
    lat: float,
    lng: float,
    radius: int = 3000,
    min_rating: float = 4.0,
    food_limit: int = 10,
    other_limit: int = 5,
) -> Dict[str, List[NearbyPlace]]:
    """
    Fetch all relevant place categories in one call.
    Restaurants are queried across multiple food types and de-duplicated.
    Returns a dict keyed by category name.
    """
    # ── food (primary) ──────────────────────────────────────────────────────
    seen_ids: set = set()
    all_food: List[NearbyPlace] = []
    for ft in _FOOD_TYPES:
        for p in _raw_nearby(lat, lng, ft, radius):
            parsed = _parse(p)
            if parsed and parsed.place_id not in seen_ids:
                seen_ids.add(parsed.place_id)
                all_food.append(parsed)

    all_food.sort(key=lambda p: p.rating or 0.0, reverse=True)
    restaurants = [p for p in all_food if p.rating and p.rating >= min_rating][:food_limit]

    # ── other categories ────────────────────────────────────────────────────
    categories = {
        "attractions": "tourist_attraction",
        "shopping": "shopping_mall",
        "parks": "park",
        "hospitals": "hospital",
        "police": "police",
        "pharmacies": "pharmacy",
    }
    result: Dict[str, List[NearbyPlace]] = {"restaurants": restaurants}
    for name, ptype in categories.items():
        result[name] = fetch_nearby_places(
            lat, lng, ptype, min_rating=min_rating, limit=other_limit, radius=radius
        )

    return result
