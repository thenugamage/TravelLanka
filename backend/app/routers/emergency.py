"""
Emergency Assistance router  —  GET /emergency/nearby
======================================================
Returns nearby hospitals, pharmacies, and police stations sorted by
straight-line distance from the user's current GPS coordinates.

Reuses the nearby_service cache so there is no extra API cost when the
same location is queried more than once within 30 minutes.
"""
from __future__ import annotations

import logging
import math
from typing import List, Optional

from fastapi import APIRouter, Query
from pydantic import BaseModel

from app.services.nearby_service import _raw_nearby, _parse

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/emergency", tags=["Emergency"])

_EMERGENCY_RADIUS = 5000   # 5 km — larger default for emergency use
_MAX_PER_CATEGORY = 8


# ── Schemas ────────────────────────────────────────────────────────────────────

class EmergencyPlace(BaseModel):
    place_id: str
    name: str
    lat: float
    lng: float
    vicinity: Optional[str] = None
    rating: Optional[float] = None
    user_ratings_total: Optional[int] = None
    open_now: Optional[bool] = None
    photo_url: Optional[str] = None
    business_status: Optional[str] = None
    distance_km: float
    types: List[str] = []


class EmergencyNearbyResponse(BaseModel):
    hospitals: List[EmergencyPlace]
    pharmacies: List[EmergencyPlace]
    police: List[EmergencyPlace]
    user_lat: float
    user_lng: float
    radius_m: int


# ── Helpers ────────────────────────────────────────────────────────────────────

def _haversine_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    """Straight-line distance between two GPS points in kilometres."""
    R = 6371.0
    dlat = math.radians(lat2 - lat1)
    dlng = math.radians(lng2 - lng1)
    a = (
        math.sin(dlat / 2) ** 2
        + math.cos(math.radians(lat1))
        * math.cos(math.radians(lat2))
        * math.sin(dlng / 2) ** 2
    )
    return R * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def _fetch_emergency_category(
    lat: float, lng: float, place_type: str, radius: int
) -> List[EmergencyPlace]:
    raw = _raw_nearby(lat, lng, place_type, radius)
    results: List[EmergencyPlace] = []
    for r in raw:
        place = _parse(r)
        if place is None:
            continue
        dist = _haversine_km(lat, lng, place.lat, place.lng)
        results.append(
            EmergencyPlace(
                place_id=place.place_id,
                name=place.name,
                lat=place.lat,
                lng=place.lng,
                vicinity=place.vicinity,
                rating=place.rating,
                user_ratings_total=place.user_ratings_total,
                open_now=place.open_now,
                photo_url=place.photo_url,
                business_status=place.business_status,
                distance_km=round(dist, 2),
                types=place.types,
            )
        )
    results.sort(key=lambda p: p.distance_km)
    return results[:_MAX_PER_CATEGORY]


# ── Endpoint ───────────────────────────────────────────────────────────────────

@router.get("/nearby", response_model=EmergencyNearbyResponse)
def get_emergency_nearby(
    lat: float = Query(..., description="User latitude"),
    lng: float = Query(..., description="User longitude"),
    radius: int = Query(_EMERGENCY_RADIUS, ge=1000, le=20000, description="Search radius in metres"),
) -> EmergencyNearbyResponse:
    """
    Return nearby hospitals, pharmacies, and police stations sorted by
    straight-line distance from the given coordinates.
    """
    hospitals  = _fetch_emergency_category(lat, lng, "hospital",  radius)
    pharmacies = _fetch_emergency_category(lat, lng, "pharmacy",  radius)
    police     = _fetch_emergency_category(lat, lng, "police",    radius)

    return EmergencyNearbyResponse(
        hospitals=hospitals,
        pharmacies=pharmacies,
        police=police,
        user_lat=lat,
        user_lng=lng,
        radius_m=radius,
    )
