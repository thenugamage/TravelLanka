"""
Google Places API enrichment service.

Populates destinations, hotels, and attractions with real data:
  - photo_url, rating, place_id, formatted_address for destinations
  - Hotels via Nearby Search (type=lodging) around each destination centre
  - Attractions via Nearby Search (type=tourist_attraction) around each destination centre

All HTTP calls use GOOGLE_MAP_BACKEND_KEY from config.
"""
from __future__ import annotations

import logging
import time
from typing import Optional

import requests
from sqlalchemy.orm import Session

from app.core.config import GOOGLE_MAP_BACKEND_KEY
from app.models.attraction import Attraction
from app.models.destination import Destination
from app.models.hotel import Hotel

logger = logging.getLogger(__name__)

_BASE = "https://maps.googleapis.com/maps/api/place"

# Google price_level → estimated LKR per night
_PRICE_LKR: dict[int, float] = {
    0: 2_500.0,
    1: 4_500.0,
    2: 9_000.0,
    3: 18_000.0,
    4: 35_000.0,
}

_CATEGORY_MAP: dict[str, str] = {
    "natural_feature": "nature",
    "park": "nature",
    "beach": "beach",
    "museum": "culture",
    "temple": "temple",
    "place_of_worship": "temple",
    "hindu_temple": "temple",
    "buddhist_temple": "temple",
    "zoo": "wildlife",
    "amusement_park": "adventure",
    "art_gallery": "culture",
    "church": "heritage",
    "mosque": "heritage",
    "stadium": "adventure",
    "aquarium": "wildlife",
    "campground": "adventure",
    "waterfall": "nature",
    "landmark": "heritage",
    "tourist_attraction": "culture",
}

# Google Place types that disqualify a result from being stored as a visitable attraction.
# Google's tourist_attraction nearby search frequently returns businesses (agencies,
# banks, shops) that have self-tagged as tourist attractions — this list prevents them
# from entering the DB.
_SKIP_TYPES: set[str] = {
    # Commercial / service businesses
    "travel_agency", "real_estate_agency", "insurance_agency",
    "accounting", "lawyer", "finance",
    # Retail / food (handled by separate tables / endpoints)
    "store", "supermarket", "grocery_or_supermarket",
    "shopping_mall", "clothing_store", "electronics_store",
    "restaurant", "cafe", "food", "bakery", "bar",
    # Transport & automotive
    "car_dealer", "car_rental", "car_wash", "gas_station",
    "taxi_stand", "bus_station", "subway_station", "transit_station",
    "parking",
    # Accommodation (already in hotels table)
    "lodging",
    # Health / emergency
    "hospital", "pharmacy", "doctor", "dentist",
    "veterinary_care", "physiotherapist",
    # Utility / civic
    "bank", "atm", "post_office", "police", "fire_station",
    "local_government_office", "city_hall", "courthouse",
    # Household services
    "laundry", "moving_company", "electrician", "plumber",
    "locksmith", "painter", "roofing_contractor",
    # Funeral / religious admin
    "funeral_home",
}


def photo_url(photo_reference: str, max_width: int = 800) -> str:
    return (
        f"{_BASE}/photo"
        f"?maxwidth={max_width}"
        f"&photoreference={photo_reference}"
        f"&key={GOOGLE_MAP_BACKEND_KEY}"
    )


def _text_search(query: str) -> Optional[dict]:
    if not GOOGLE_MAP_BACKEND_KEY:
        return None
    try:
        r = requests.get(
            f"{_BASE}/textsearch/json",
            params={"query": query, "key": GOOGLE_MAP_BACKEND_KEY},
            timeout=8,
        )
        results = r.json().get("results", [])
        return results[0] if results else None
    except Exception as exc:
        logger.error("Places text search failed for %r: %s", query, exc)
        return None


def _nearby_search(lat: float, lng: float, place_type: str, radius: int = 8000) -> list[dict]:
    if not GOOGLE_MAP_BACKEND_KEY:
        return []
    try:
        r = requests.get(
            f"{_BASE}/nearbysearch/json",
            params={
                "location": f"{lat},{lng}",
                "radius": radius,
                "type": place_type,
                "key": GOOGLE_MAP_BACKEND_KEY,
            },
            timeout=8,
        )
        return r.json().get("results", [])
    except Exception as exc:
        logger.error("Places nearby search failed (%s): %s", place_type, exc)
        return []


def _infer_category(types: list[str]) -> str:
    for t in types:
        if t in _CATEGORY_MAP:
            return _CATEGORY_MAP[t]
    return "culture"


# ── Destination enrichment ────────────────────────────────────────────────────

def enrich_destination(dest: Destination) -> bool:
    """
    Fetch Google Places data for one destination and update the ORM object in-place.
    Returns True if any field changed.
    """
    place = _text_search(f"{dest.name} Sri Lanka")
    if not place:
        return False

    changed = False

    def _set(attr: str, value):
        nonlocal changed
        if value and not getattr(dest, attr):
            setattr(dest, attr, value)
            changed = True

    _set("google_place_id", place.get("place_id"))
    _set("rating", place.get("rating"))
    _set("user_ratings_total", place.get("user_ratings_total"))
    _set("formatted_address", place.get("formatted_address"))

    if not dest.photo_url:
        photos = place.get("photos", [])
        if photos:
            dest.photo_url = photo_url(photos[0]["photo_reference"])
            changed = True

    return changed


def enrich_all_destinations(db: Session) -> dict:
    """
    Enrich every destination missing photo_url or google_place_id.
    Returns {"updated": N, "skipped": M}.
    """
    if not GOOGLE_MAP_BACKEND_KEY:
        return {"error": "GOOGLE_MAP_BACKEND_KEY not configured"}

    dests = db.query(Destination).all()
    updated = skipped = 0

    for dest in dests:
        if dest.photo_url and dest.google_place_id:
            skipped += 1
            continue
        if enrich_destination(dest):
            updated += 1
        time.sleep(0.05)

    db.commit()
    return {"updated": updated, "skipped": skipped}


# ── Hotel enrichment ──────────────────────────────────────────────────────────

def fetch_hotels_for_destination(dest: Destination, db: Session, max_results: int = 10) -> int:
    """
    Fetch hotels from Google Places Nearby Search around a destination.
    Upserts by google_place_id; returns count of rows upserted.
    """
    if not GOOGLE_MAP_BACKEND_KEY or not dest.lat or not dest.lng:
        return 0

    results = _nearby_search(dest.lat, dest.lng, "lodging")
    count = 0

    for r in results[:max_results]:
        place_id = r.get("place_id")
        if not place_id:
            continue

        photos = r.get("photos", [])
        p_url = photo_url(photos[0]["photo_reference"]) if photos else None
        loc = r.get("geometry", {}).get("location", {})
        price_level = r.get("price_level")
        price_lkr = _PRICE_LKR.get(price_level, 8_000.0) if price_level is not None else 8_000.0

        existing = db.query(Hotel).filter(Hotel.google_place_id == place_id).first()
        if existing:
            existing.rating = r.get("rating", existing.rating)
            existing.user_ratings_total = r.get("user_ratings_total", existing.user_ratings_total)
            existing.business_status = r.get("business_status", existing.business_status)
            if p_url and not existing.photo_url:
                existing.photo_url = p_url
        else:
            db.add(Hotel(
                destination_id=dest.id,
                google_place_id=place_id,
                name=r.get("name", "Unknown Hotel"),
                address=r.get("vicinity"),
                rating=r.get("rating"),
                user_ratings_total=r.get("user_ratings_total"),
                price_level=price_level,
                price_per_night_lkr=price_lkr,
                photo_url=p_url,
                business_status=r.get("business_status"),
                lat=loc.get("lat"),
                lng=loc.get("lng"),
            ))
        count += 1

    db.commit()
    return count


# ── Attraction enrichment ─────────────────────────────────────────────────────

def fetch_attractions_for_destination(dest: Destination, db: Session, max_results: int = 15) -> int:
    """
    Fetch tourist attractions from Google Places Nearby Search.
    Skips duplicates by google_place_id; returns count of new rows added.
    """
    if not GOOGLE_MAP_BACKEND_KEY or not dest.lat or not dest.lng:
        return 0

    results = _nearby_search(dest.lat, dest.lng, "tourist_attraction", radius=10_000)
    count = 0

    for r in results[:max_results]:
        place_id = r.get("place_id")
        if not place_id:
            continue

        # Skip businesses that are not genuine tourist attractions
        place_types: list[str] = r.get("types", [])
        if set(place_types) & _SKIP_TYPES:
            logger.debug("Skipping non-attraction %r (types: %s)", r.get("name"), place_types)
            continue

        # Skip permanently closed places and low-rated results (< 3.5)
        if r.get("business_status") == "CLOSED_PERMANENTLY":
            continue
        if (r.get("rating") or 0) < 3.5:
            continue

        existing = db.query(Attraction).filter(Attraction.google_place_id == place_id).first()
        if existing:
            existing.rating = r.get("rating", existing.rating)
            existing.user_ratings_total = r.get("user_ratings_total", existing.user_ratings_total)
            existing.business_status = r.get("business_status", existing.business_status)
            continue

        photos = r.get("photos", [])
        p_url = photo_url(photos[0]["photo_reference"]) if photos else None
        loc = r.get("geometry", {}).get("location", {})
        category = _infer_category(place_types)
        ratings_total = r.get("user_ratings_total") or 0
        popularity = min(ratings_total / 5000.0, 1.0)

        db.add(Attraction(
            destination_id=dest.id,
            google_place_id=place_id,
            name=r.get("name", "Unknown"),
            category=category,
            lat=loc.get("lat"),
            lng=loc.get("lng"),
            address=r.get("vicinity"),
            rating=r.get("rating"),
            user_ratings_total=ratings_total,
            photo_url=p_url,
            business_status=r.get("business_status"),
            popularity=popularity,
        ))
        count += 1

    db.commit()
    return count


# ── Full enrichment ───────────────────────────────────────────────────────────

def enrich_all_places(db: Session) -> dict:
    """
    Run full enrichment pass: destinations → hotels → attractions for every destination.
    Respects a small sleep between destinations to stay within Google QPM limits.
    """
    if not GOOGLE_MAP_BACKEND_KEY:
        return {"error": "GOOGLE_MAP_BACKEND_KEY not configured"}

    dest_result = enrich_all_destinations(db)
    hotel_total = att_total = 0

    for dest in db.query(Destination).all():
        hotel_total += fetch_hotels_for_destination(dest, db)
        att_total += fetch_attractions_for_destination(dest, db)
        time.sleep(0.15)

    return {
        "destinations": dest_result,
        "hotels_upserted": hotel_total,
        "attractions_added": att_total,
    }
