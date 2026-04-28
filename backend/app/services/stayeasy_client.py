from __future__ import annotations

import logging
from typing import Optional

import requests

from app.core.config import STAYEASY_API_URL

logger = logging.getLogger(__name__)

_TIMEOUT = 3  # seconds — short so Render cold-start doesn't block the CSP

# Type alias: destination name (lowercase) → list of hotels
StayEasyCache = dict[str, list["StayEasyHotel"]]


class StayEasyHotel:
    """Parsed hotel record from the StayEasy API."""

    __slots__ = (
        "id", "name", "type", "price_per_night_lkr",
        "rating", "lat", "lng", "photo_url", "amenities",
    )

    def __init__(self, data: dict) -> None:
        self.id: str = data["id"]
        self.name: str = data["name"]
        self.type: str = data.get("type", "mid-range")
        self.price_per_night_lkr: float = float(data.get("price_per_night_lkr", 5000))
        self.rating: float = float(data.get("rating", 3.5))
        self.lat: Optional[float] = data.get("lat")
        self.lng: Optional[float] = data.get("lng")
        self.photo_url: Optional[str] = data.get("photo_url")
        self.amenities: list[str] = data.get("amenities", [])


def fetch_all_hotels() -> StayEasyCache:
    """
    Single call to fetch every hotel from StayEasy.
    Returns a dict keyed by lowercase destination name.
    Falls back to empty dict on any failure — callers must handle this.
    """
    if not STAYEASY_API_URL:
        return {}
    try:
        resp = requests.get(f"{STAYEASY_API_URL}/hotels", timeout=_TIMEOUT)
        resp.raise_for_status()
        cache: StayEasyCache = {}
        for h in resp.json().get("hotels", []):
            key = h.get("destination", "").lower()
            cache.setdefault(key, []).append(StayEasyHotel(h))
        logger.info("StayEasy: loaded %d hotels", sum(len(v) for v in cache.values()))
        return cache
    except Exception as exc:
        logger.warning("StayEasy bulk fetch failed: %s", exc)
        return {}


def pick_best(hotels: list[StayEasyHotel], accommodation_type: Optional[str]) -> Optional[StayEasyHotel]:
    """Select the best hotel from an already-fetched list using the same priority logic."""
    if not hotels:
        return None
    t = (accommodation_type or "").lower()
    if "luxury" in t or "resort" in t:
        return max(hotels, key=lambda h: h.price_per_night_lkr)
    elif "budget" in t or "hostel" in t or "cheap" in t:
        return min(hotels, key=lambda h: h.price_per_night_lkr)
    else:
        # Mid-range: prefer hotels explicitly typed as "mid-range"; fall back to highest-rated
        mid = [h for h in hotels if "mid" in h.type.lower()]
        pool = mid if mid else hotels
        return max(pool, key=lambda h: h.rating)


