"""
collect_sri_lanka_places.py  —  cost-optimised
───────────────────────────────────────────────
Collects Sri Lanka POIs from Google Places Nearby Search API.

Cost-minimisation strategy
──────────────────────────
  1. Progress checkpoint  — completed (point, type) keys are never re-queried.
  2. DB pre-check         — if the DB already has ≥ --min-coverage places for a
                            (location, category), the query is skipped entirely.
  3. Adaptive pagination  — page 2/3 are only requested when page 1 returned
                            exactly 20 results (i.e. more exist).  Otherwise the
                            query is considered exhausted and no extra call is made.
  4. place_id dedup       — ON CONFLICT (google_place_id) prevents re-inserting
                            known places even across overlapping search radii.
  5. Hard limits          — --max-requests and --max-budget abort before overspend.
  6. Cost estimate+confirm— printed before any real API call; requires --yes or
                            interactive confirmation when estimated cost > $1.

Price model (2024, Places API Nearby Search):
  $0.032 per request  |  Free tier: $200/month → ~6,250 free requests/month

Recommended workflow
────────────────────
  # Step 1 — dry-run: see what would happen, no API calls
  python scripts/collect_sri_lanka_places.py --dry-run

  # Step 2 — tiny test: 1 point, 1 category (~3–5 requests ≈ $0.16)
  python scripts/collect_sri_lanka_places.py --category emergency --point Colombo

  # Step 3 — verify DB + search
  curl "http://localhost:8000/poi/nearby?lat=6.9271&lng=79.8612&radius=5&category=emergency"

  # Step 4 — expand one category, first-page-only (cheap)
  python scripts/collect_sri_lanka_places.py --category attraction --tier 1 --first-page-only

  # Step 5 — full priority-1 cities, budget-capped
  python scripts/collect_sri_lanka_places.py --tier 1 --max-budget 5.00 --yes

  # Step 6 — full collection (days later, resume automatically)
  python scripts/collect_sri_lanka_places.py
"""

from __future__ import annotations

import argparse
import json
import logging
import os
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import googlemaps
from sqlalchemy import create_engine, text
from sqlalchemy.orm import sessionmaker

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s  %(levelname)-7s  %(message)s",
    datefmt="%H:%M:%S",
)
log = logging.getLogger(__name__)

# ── Config ────────────────────────────────────────────────────────────────────

DATABASE_URL = os.getenv(
    "DATABASE_URL",
    "postgresql+psycopg://travellanka:travellanka@db:5432/travellanka",
)
API_KEY = os.getenv("GOOGLE_MAP_BACKEND_KEY", "")

CHECKPOINT_FILE = Path(__file__).parent / ".collect_progress.json"

PRICE_PER_REQUEST = 0.032        # USD per Nearby Search call (2024 pricing)
COST_WARN_THRESHOLD = 1.00       # USD — prompt for confirmation above this
MIN_COVERAGE_DEFAULT = 8         # skip query if DB already has this many places nearby

# ── Sri Lanka bounding box ────────────────────────────────────────────────────

SL_BOUNDS = {"min_lat": 5.85, "max_lat": 9.90, "min_lng": 79.60, "max_lng": 81.95}


def _in_sri_lanka(lat, lng) -> bool:
    if lat is None or lng is None:
        return False
    return (
        SL_BOUNDS["min_lat"] <= lat <= SL_BOUNDS["max_lat"]
        and SL_BOUNDS["min_lng"] <= lng <= SL_BOUNDS["max_lng"]
    )


# ── Coverage points with priority tiers ──────────────────────────────────────
#
# Tier 1 — major tourist cities (collected first; highest ROI per API call)
# Tier 2 — popular tourist spots / provincial capitals
# Tier 3 — smaller towns (collected last; lowest priority)

COVERAGE_POINTS: list[dict] = [
    # ── TIER 1: Major cities & top tourist destinations ───────────────────────
    {"name": "Colombo",         "lat": 6.9271,  "lng": 79.8612, "tier": 1},
    {"name": "Kandy",           "lat": 7.2906,  "lng": 80.6337, "tier": 1},
    {"name": "Galle",           "lat": 6.0535,  "lng": 80.2210, "tier": 1},
    {"name": "Ella",            "lat": 6.8721,  "lng": 81.0465, "tier": 1},
    {"name": "Nuwara Eliya",    "lat": 6.9497,  "lng": 80.7891, "tier": 1},
    {"name": "Sigiriya",        "lat": 7.9570,  "lng": 80.7600, "tier": 1},
    {"name": "Anuradhapura",    "lat": 8.3114,  "lng": 80.4037, "tier": 1},
    {"name": "Trincomalee",     "lat": 8.5874,  "lng": 81.2152, "tier": 1},
    {"name": "Negombo",         "lat": 7.2083,  "lng": 79.8358, "tier": 1},
    {"name": "Arugam Bay",      "lat": 6.8393,  "lng": 81.8347, "tier": 1},
    {"name": "Jaffna",          "lat": 9.6615,  "lng": 80.0255, "tier": 1},
    # ── TIER 2: Popular tourist spots / secondary cities ──────────────────────
    {"name": "Mirissa",         "lat": 5.9483,  "lng": 80.4716, "tier": 2},
    {"name": "Hikkaduwa",       "lat": 6.1395,  "lng": 80.1030, "tier": 2},
    {"name": "Unawatuna",       "lat": 6.0100,  "lng": 80.2492, "tier": 2},
    {"name": "Dambulla",        "lat": 7.8675,  "lng": 80.6517, "tier": 2},
    {"name": "Polonnaruwa",     "lat": 7.9403,  "lng": 81.0188, "tier": 2},
    {"name": "Habarana",        "lat": 8.0500,  "lng": 80.7500, "tier": 2},
    {"name": "Hambantota",      "lat": 6.1241,  "lng": 81.1185, "tier": 2},
    {"name": "Matara",          "lat": 5.9549,  "lng": 80.5550, "tier": 2},
    {"name": "Yala",            "lat": 6.3722,  "lng": 81.5197, "tier": 2},
    {"name": "Udawalawe",       "lat": 6.4742,  "lng": 80.8993, "tier": 2},
    {"name": "Pinnawala",       "lat": 7.3028,  "lng": 80.3828, "tier": 2},
    {"name": "Tangalle",        "lat": 6.0245,  "lng": 80.7963, "tier": 2},
    {"name": "Weligama",        "lat": 5.9750,  "lng": 80.4281, "tier": 2},
    {"name": "Kalutara",        "lat": 6.5854,  "lng": 79.9607, "tier": 2},
    {"name": "Pasikudah",       "lat": 7.9290,  "lng": 81.5560, "tier": 2},
    {"name": "Batticaloa",      "lat": 7.7170,  "lng": 81.7000, "tier": 2},
    {"name": "Haputale",        "lat": 6.7688,  "lng": 80.9558, "tier": 2},
    {"name": "Badulla",         "lat": 6.9895,  "lng": 81.0557, "tier": 2},
    {"name": "Nilaveli",        "lat": 8.7300,  "lng": 81.2100, "tier": 2},
    {"name": "Kataragama",      "lat": 6.4100,  "lng": 81.3340, "tier": 2},
    {"name": "Kitulgala",       "lat": 6.9994,  "lng": 80.4144, "tier": 2},
    {"name": "Adams Peak",      "lat": 6.8096,  "lng": 80.4994, "tier": 2},
    {"name": "Sinharaja",       "lat": 6.4200,  "lng": 80.4700, "tier": 2},
    {"name": "Kalpitiya",       "lat": 8.2333,  "lng": 79.7500, "tier": 2},
    {"name": "Mount Lavinia",   "lat": 6.8392,  "lng": 79.8647, "tier": 2},
    {"name": "Beruwala",        "lat": 6.4783,  "lng": 79.9819, "tier": 2},
    {"name": "Matale",          "lat": 7.4675,  "lng": 80.6233, "tier": 2},
    {"name": "Bandarawela",     "lat": 6.8300,  "lng": 80.9800, "tier": 2},
    {"name": "Dikwella",        "lat": 5.9700,  "lng": 80.6700, "tier": 2},
    {"name": "Hiriketiya",      "lat": 5.9605,  "lng": 80.6205, "tier": 2},
    # ── TIER 3: Smaller towns — broader nationwide coverage ───────────────────
    {"name": "Moratuwa",        "lat": 6.7731,  "lng": 79.8811, "tier": 3},
    {"name": "Panadura",        "lat": 6.7125,  "lng": 79.9036, "tier": 3},
    {"name": "Dehiwala",        "lat": 6.8428,  "lng": 79.8697, "tier": 3},
    {"name": "Maharagama",      "lat": 6.8467,  "lng": 79.9283, "tier": 3},
    {"name": "Kotte",           "lat": 6.8920,  "lng": 79.8960, "tier": 3},
    {"name": "Malabe",          "lat": 6.9069,  "lng": 79.9750, "tier": 3},
    {"name": "Kelaniya",        "lat": 7.0011,  "lng": 79.9203, "tier": 3},
    {"name": "Gampaha",         "lat": 7.0917,  "lng": 79.9997, "tier": 3},
    {"name": "Wadduwa",         "lat": 6.6681,  "lng": 79.9333, "tier": 3},
    {"name": "Aluthgama",       "lat": 6.4375,  "lng": 80.0128, "tier": 3},
    {"name": "Ambalangoda",     "lat": 6.2344,  "lng": 80.0556, "tier": 3},
    {"name": "Kosgoda",         "lat": 6.1836,  "lng": 80.0608, "tier": 3},
    {"name": "Kurunegala",      "lat": 7.4867,  "lng": 80.3647, "tier": 3},
    {"name": "Puttalam",        "lat": 8.0362,  "lng": 79.8283, "tier": 3},
    {"name": "Chilaw",          "lat": 7.5761,  "lng": 79.7953, "tier": 3},
    {"name": "Ratnapura",       "lat": 6.6828,  "lng": 80.3993, "tier": 3},
    {"name": "Kegalle",         "lat": 7.2514,  "lng": 80.3464, "tier": 3},
    {"name": "Avissawella",     "lat": 6.9514,  "lng": 80.2131, "tier": 3},
    {"name": "Gampola",         "lat": 7.1650,  "lng": 80.5714, "tier": 3},
    {"name": "Hatton",          "lat": 6.8942,  "lng": 80.5958, "tier": 3},
    {"name": "Wellawaya",       "lat": 6.7333,  "lng": 81.1011, "tier": 3},
    {"name": "Monaragala",      "lat": 6.8731,  "lng": 81.3506, "tier": 3},
    {"name": "Mahiyanganaya",   "lat": 7.3322,  "lng": 81.0017, "tier": 3},
    {"name": "Ahangama",        "lat": 5.9667,  "lng": 80.3667, "tier": 3},
    {"name": "Embilipitiya",    "lat": 6.3414,  "lng": 80.8481, "tier": 3},
    {"name": "Tissamaharama",   "lat": 6.2836,  "lng": 81.2872, "tier": 3},
    {"name": "Vavuniya",        "lat": 8.7514,  "lng": 80.4975, "tier": 3},
    {"name": "Mannar",          "lat": 8.9769,  "lng": 79.9042, "tier": 3},
    {"name": "Kilinochchi",     "lat": 9.3803,  "lng": 80.4011, "tier": 3},
    {"name": "Ampara",          "lat": 7.2992,  "lng": 81.6747, "tier": 3},
    {"name": "Pottuvil",        "lat": 6.8793,  "lng": 81.8306, "tier": 3},
    {"name": "Kinniya",         "lat": 8.4811,  "lng": 81.2225, "tier": 3},
    {"name": "Nanu Oya",        "lat": 6.9700,  "lng": 80.7300, "tier": 3},
]


def _build_coverage_points(max_tier: int = 3) -> list[dict]:
    """Return coverage points up to `max_tier`, deduped by rounded coordinate, tier-ordered."""
    seen: set[tuple] = set()
    result: list[dict] = []
    for p in sorted(COVERAGE_POINTS, key=lambda x: x["tier"]):
        if p["tier"] > max_tier:
            continue
        key = (round(p["lat"], 2), round(p["lng"], 2))
        if key not in seen:
            seen.add(key)
            result.append(p)
    return result


# ── Collection configuration ──────────────────────────────────────────────────

COLLECTION_CONFIG: dict[str, dict] = {
    "accommodation": {
        "google_types": ["lodging"],
        "radius": 6000,
    },
    "food": {
        "google_types": ["restaurant", "cafe", "bakery", "bar"],
        "radius": 3000,
    },
    "emergency": {
        "google_types": ["hospital", "pharmacy", "police"],
        "radius": 10000,
    },
    "banking": {
        "google_types": ["bank", "atm"],
        "radius": 3000,
    },
    "transport": {
        "google_types": [
            "gas_station", "bus_station",
            "train_station", "transit_station",
        ],
        "radius": 5000,
    },
    "shopping": {
        "google_types": [
            "supermarket", "grocery_or_supermarket",
            "shopping_mall", "convenience_store",
        ],
        "radius": 3000,
    },
    "parks": {
        "google_types": ["park", "amusement_park", "zoo", "aquarium"],
        "radius": 8000,
    },
    "attraction": {
        "google_types": [
            "tourist_attraction", "museum",
            "natural_feature", "place_of_worship", "art_gallery",
        ],
        "radius": 10000,
    },
}

# ── Category / subcategory inference ─────────────────────────────────────────

_TYPE_TO_CAT_SUB: dict[str, tuple[str, str]] = {
    "lodging":                    ("accommodation", "hotel"),
    "restaurant":                 ("food", "restaurant"),
    "cafe":                       ("food", "cafe"),
    "bakery":                     ("food", "bakery"),
    "bar":                        ("food", "bar"),
    "meal_delivery":              ("food", "restaurant"),
    "meal_takeaway":              ("food", "restaurant"),
    "hospital":                   ("emergency", "hospital"),
    "pharmacy":                   ("emergency", "pharmacy"),
    "police":                     ("emergency", "police"),
    "fire_station":               ("emergency", "fire_station"),
    "doctor":                     ("emergency", "clinic"),
    "dentist":                    ("emergency", "clinic"),
    "bank":                       ("banking", "bank"),
    "atm":                        ("banking", "atm"),
    "gas_station":                ("transport", "fuel_station"),
    "bus_station":                ("transport", "bus_station"),
    "train_station":              ("transport", "train_station"),
    "transit_station":            ("transport", "transit"),
    "subway_station":             ("transport", "train_station"),
    "taxi_stand":                 ("transport", "taxi_stand"),
    "supermarket":                ("shopping", "supermarket"),
    "grocery_or_supermarket":     ("shopping", "grocery"),
    "convenience_store":          ("shopping", "convenience"),
    "shopping_mall":              ("shopping", "mall"),
    "clothing_store":             ("shopping", "store"),
    "electronics_store":          ("shopping", "store"),
    "hardware_store":             ("shopping", "store"),
    "book_store":                 ("shopping", "store"),
    "park":                       ("parks", "park"),
    "amusement_park":             ("parks", "amusement"),
    "zoo":                        ("parks", "zoo"),
    "aquarium":                   ("parks", "aquarium"),
    "stadium":                    ("parks", "stadium"),
    "bowling_alley":              ("parks", "recreation"),
    "spa":                        ("parks", "spa"),
    "museum":                     ("attraction", "museum"),
    "art_gallery":                ("attraction", "art_gallery"),
    "natural_feature":            ("attraction", "nature"),
    "place_of_worship":           ("attraction", "temple"),
    "hindu_temple":               ("attraction", "temple"),
    "mosque":                     ("attraction", "mosque"),
    "church":                     ("attraction", "church"),
    "campground":                 ("attraction", "nature"),
    "tourist_attraction":         ("attraction", "landmark"),
}

_ACCOMMODATION_NAME_KEYWORDS: dict[str, str] = {
    "villa":        "villa",
    "resort":       "resort",
    "guest house":  "guesthouse",
    "guesthouse":   "guesthouse",
    "rest house":   "guesthouse",
    "hostel":       "hostel",
    "backpacker":   "hostel",
    "homestay":     "homestay",
    "home stay":    "homestay",
    "boutique":     "boutique_hotel",
    "cottage":      "cottage",
    "bungalow":     "bungalow",
    "eco lodge":    "eco_lodge",
    "eco-lodge":    "eco_lodge",
    "eco resort":   "eco_lodge",
    "glamping":     "camping",
    "camping":      "camping",
    "camp":         "camping",
    "apartment":    "apartment",
    "apartments":   "apartment",
    "serviced":     "apartment",
    "suite":        "boutique_hotel",
}

_ATTRACTION_NAME_KEYWORDS: dict[str, str] = {
    "beach":        "beach",
    "waterfall":    "waterfall",
    "falls":        "waterfall",
    "temple":       "temple",
    "kovil":        "temple",
    "dagoba":       "temple",
    "stupa":        "temple",
    "vihara":       "temple",
    "pagoda":       "temple",
    "mosque":       "mosque",
    "church":       "church",
    "cathedral":    "church",
    "museum":       "museum",
    "wildlife":     "wildlife",
    "national park":"wildlife",
    "safari":       "wildlife",
    "viewpoint":    "viewpoint",
    "view point":   "viewpoint",
    "observation":  "viewpoint",
    "lookout":      "viewpoint",
    "hiking":       "hiking",
    "trek":         "hiking",
    "trail":        "hiking",
    "heritage":     "heritage",
    "fort":         "heritage",
    "ruins":        "heritage",
    "ancient":      "heritage",
    "rock":         "nature",
    "cave":         "nature",
    "garden":       "nature",
    "botanical":    "nature",
    "lake":         "nature",
    "lagoon":       "nature",
    "river":        "nature",
    "lighthouse":   "landmark",
    "monument":     "landmark",
    "statue":       "landmark",
    "gallery":      "art_gallery",
    "cultural":     "cultural",
    "historical":   "heritage",
    "hot spring":   "nature",
    "mangrove":     "nature",
    "sanctuary":    "wildlife",
    "reserve":      "wildlife",
    "dam":          "nature",
    "tea":          "cultural",
    "spice":        "cultural",
}

_FOOD_NAME_KEYWORDS: dict[str, str] = {
    "seafood":      "seafood",
    "fish":         "seafood",
    "crab":         "seafood",
    "prawn":        "seafood",
    "fine dining":  "fine_dining",
    "street food":  "street_food",
    "food court":   "food_court",
    "kottu":        "local",
    "hoppers":      "local",
    "roti":         "local",
    "rice":         "local",
}

_SKIP_TYPES: set[str] = {
    "travel_agency", "real_estate_agency", "insurance_agency",
    "accounting", "lawyer", "finance",
    "car_dealer", "car_wash",
    "moving_company", "electrician", "plumber", "locksmith",
    "painter", "roofing_contractor", "general_contractor",
    "funeral_home", "storage",
    "veterinary_care",
    "local_government_office", "city_hall", "courthouse",
    "embassy",
}


def _infer_category_subcategory(
    google_types: list[str], name: str
) -> tuple[str, str]:
    types_set = set(google_types)
    if types_set & _SKIP_TYPES:
        return ("skip", "skip")

    cat, sub = "attraction", "landmark"
    for t in google_types:
        if t in _TYPE_TO_CAT_SUB:
            cat, sub = _TYPE_TO_CAT_SUB[t]
            break

    name_lower = name.lower()
    if cat == "accommodation":
        for kw, refined in _ACCOMMODATION_NAME_KEYWORDS.items():
            if kw in name_lower:
                sub = refined
                break
    elif cat == "attraction":
        for kw, refined in _ATTRACTION_NAME_KEYWORDS.items():
            if kw in name_lower:
                sub = refined
                break
    elif cat == "food":
        for kw, refined in _FOOD_NAME_KEYWORDS.items():
            if kw in name_lower:
                sub = refined
                break

    return (cat, sub)


# ── Photo URL helper ──────────────────────────────────────────────────────────

def _photo_url(photo_reference: str, api_key: str, max_width: int = 600) -> str | None:
    if not photo_reference:
        return None
    return (
        f"https://maps.googleapis.com/maps/api/place/photo"
        f"?maxwidth={max_width}&photoreference={photo_reference}&key={api_key}"
    )


# ── Budget tracker ────────────────────────────────────────────────────────────

class RequestBudget:
    """Tracks API call count and cost; enforces configurable limits."""

    def __init__(self, max_requests: int | None, max_budget: float | None):
        self.max_requests = max_requests
        self.max_budget   = max_budget
        self.requests     = 0
        self.cost         = 0.0

    def add(self, n: int = 1) -> None:
        self.requests += n
        self.cost     += n * PRICE_PER_REQUEST

    def stop_reason(self) -> str | None:
        """Return a stop message if a limit is exceeded, else None."""
        if self.max_requests is not None and self.requests >= self.max_requests:
            return f"request limit reached ({self.requests}/{self.max_requests})"
        if self.max_budget is not None and self.cost >= self.max_budget:
            return f"budget limit reached (${self.cost:.3f} / ${self.max_budget:.2f})"
        return None

    def summary(self) -> str:
        return f"{self.requests} requests · ${self.cost:.3f}"


# ── DB helpers ────────────────────────────────────────────────────────────────

def _count_existing_in_db(conn, lat: float, lng: float, radius_m: int, category: str) -> int:
    """Count places in DB within bounding box for a category (fast index scan)."""
    delta = (radius_m / 1_000.0) / 111.0
    row = conn.execute(text("""
        SELECT COUNT(*) FROM places
        WHERE lat BETWEEN :min_lat AND :max_lat
          AND lng BETWEEN :min_lng AND :max_lng
          AND category = :cat
    """), {
        "min_lat": lat - delta, "max_lat": lat + delta,
        "min_lng": lng - delta, "max_lng": lng + delta,
        "cat": category,
    }).fetchone()
    return row[0] if row else 0


def _count_category_total(conn, category: str) -> int:
    row = conn.execute(
        text("SELECT COUNT(*) FROM places WHERE category = :cat"),
        {"cat": category},
    ).fetchone()
    return row[0] if row else 0


# ── Progress checkpoint ───────────────────────────────────────────────────────

def _load_progress() -> set[str]:
    if CHECKPOINT_FILE.exists():
        try:
            return set(json.loads(CHECKPOINT_FILE.read_text()))
        except Exception:
            pass
    return set()


def _save_progress(done: set[str]) -> None:
    try:
        CHECKPOINT_FILE.write_text(json.dumps(sorted(done)))
    except Exception as exc:
        log.warning("Could not save progress checkpoint: %s", exc)


# ── Adaptive nearby search ────────────────────────────────────────────────────

def _nearby_pages(
    gmaps: googlemaps.Client,
    lat: float,
    lng: float,
    radius: int,
    place_type: str,
    paginate: bool = True,
    call_delay: float = 0.5,
    page_delay: float = 2.2,
) -> tuple[list[dict], int]:
    """
    Adaptive paginated Nearby Search.

    Returns (results, pages_fetched).
    Page 2 / 3 are only fetched when the previous page returned exactly 20
    results — meaning Google has more.  This avoids paying for extra pages
    when the first page already contains all available results.
    """
    api_calls = 0
    results: list[dict] = []

    try:
        resp = gmaps.places_nearby(
            location=(lat, lng),
            radius=radius,
            type=place_type,
            language="en",
        )
        api_calls += 1
        time.sleep(call_delay)
    except Exception as exc:
        log.warning("  Nearby search failed [%s @ %.4f,%.4f]: %s", place_type, lat, lng, exc)
        return [], 0

    page_results = resp.get("results", [])
    results.extend(page_results)

    if not paginate:
        return results, api_calls

    for _page in range(2):      # up to 2 additional pages (3 total)
        # Only continue if this page was full (= more results exist on server)
        if len(page_results) < 20:
            break
        token = resp.get("next_page_token")
        if not token:
            break
        time.sleep(page_delay)  # Google requires ≥2 s before next-page call
        try:
            resp = gmaps.places_nearby(page_token=token, language="en")
            api_calls += 1
            time.sleep(call_delay)
        except Exception as exc:
            log.warning("  Pagination failed: %s", exc)
            break
        page_results = resp.get("results", [])
        results.extend(page_results)

    return results, api_calls


# ── DB upsert ─────────────────────────────────────────────────────────────────

_UPSERT_SQL = text("""
    INSERT INTO places (
        google_place_id, name, category, subcategory,
        lat, lng, address, destination_name,
        rating, user_ratings_total, price_level,
        photo_url, business_status, open_now, google_types
    )
    VALUES (
        :google_place_id, :name, :category, :subcategory,
        :lat, :lng, :address, :destination_name,
        :rating, :user_ratings_total, :price_level,
        :photo_url, :business_status, :open_now, :google_types
    )
    ON CONFLICT (google_place_id) DO UPDATE SET
        rating             = EXCLUDED.rating,
        user_ratings_total = EXCLUDED.user_ratings_total,
        business_status    = EXCLUDED.business_status,
        open_now           = EXCLUDED.open_now,
        photo_url          = COALESCE(places.photo_url, EXCLUDED.photo_url)
""")


def _upsert_place(conn, row: dict) -> bool:
    try:
        result = conn.execute(_UPSERT_SQL, row)
        return result.rowcount > 0
    except Exception as exc:
        log.warning("  DB upsert failed for %r: %s", row.get("name"), exc)
        return False


# ── Cost estimation ───────────────────────────────────────────────────────────

def _estimate_no_db(
    coverage: list[dict],
    categories: list[str],
    done: set[str],
    paginate: bool,
) -> dict:
    """Estimate without connecting to DB — counts all non-checkpointed queries."""
    total_queries = already_done = 0
    for point in coverage:
        for cat in categories:
            for gtype in COLLECTION_CONFIG[cat]["google_types"]:
                total_queries += 1
                ck = f"{point['name']}::{cat}::{gtype}"
                if ck in done:
                    already_done += 1

    remaining = total_queries - already_done
    if paginate:
        est_requests = int(remaining * 1.60)   # first page + ~40% page2 + ~20% page3
    else:
        est_requests = remaining

    return {
        "total_queries": total_queries,
        "already_done":  already_done,
        "db_skippable":  0,
        "remaining":     remaining,
        "est_requests":  est_requests,
        "est_cost":      est_requests * PRICE_PER_REQUEST,
    }


def _estimate(
    coverage: list[dict],
    categories: list[str],
    done: set[str],
    engine,
    min_coverage: int,
    paginate: bool,
) -> dict:
    """
    Estimate API usage without making any calls.
    Uses DB counts to predict how many queries will be skipped.
    """
    total_queries = already_done = db_skippable = remaining = 0

    with engine.connect() as conn:
        for point in coverage:
            for cat in categories:
                cfg = COLLECTION_CONFIG[cat]
                for gtype in cfg["google_types"]:
                    total_queries += 1
                    ck = f"{point['name']}::{cat}::{gtype}"
                    if ck in done:
                        already_done += 1
                        continue
                    existing = _count_existing_in_db(
                        conn, point["lat"], point["lng"], cfg["radius"], cat
                    )
                    if existing >= min_coverage:
                        db_skippable += 1
                        continue
                    remaining += 1

    # Estimate: page 1 always; ~40% of queries yield a full first page
    # (triggers page 2); ~20% yield a full second page (triggers page 3).
    if paginate:
        est_requests = int(remaining * 1 + remaining * 0.40 + remaining * 0.20)
    else:
        est_requests = remaining

    return {
        "total_queries":  total_queries,
        "already_done":   already_done,
        "db_skippable":   db_skippable,
        "remaining":      remaining,
        "est_requests":   est_requests,
        "est_cost":       est_requests * PRICE_PER_REQUEST,
    }


# ── Main collection loop ──────────────────────────────────────────────────────

def collect(
    gmaps,
    engine,
    coverage: list[dict],
    categories: list[str],
    budget: RequestBudget,
    paginate: bool = True,
    dry_run: bool = False,
    min_rating: float = 0.0,
    min_coverage: int = MIN_COVERAGE_DEFAULT,
    max_places_per_category: int | None = None,
    skip_existing: bool = True,
    reset_progress: bool = False,
) -> dict:
    done         = set() if reset_progress else _load_progress()
    total_new    = 0
    total_skip   = 0
    total_dupe   = 0

    for pt_idx, point in enumerate(coverage, 1):
        pt_name = point["name"]
        pt_lat  = point["lat"]
        pt_lng  = point["lng"]
        pt_tier = point.get("tier", 3)

        log.info(
            "\n[%d/%d] %s  (tier %d · %.4f, %.4f)",
            pt_idx, len(coverage), pt_name, pt_tier, pt_lat, pt_lng,
        )

        for category in categories:
            cfg = COLLECTION_CONFIG[category]

            # ── Check per-category total cap ───────────────────────────────
            if max_places_per_category and not dry_run:
                with engine.connect() as conn:
                    cat_total = _count_category_total(conn, category)
                if cat_total >= max_places_per_category:
                    log.info(
                        "  [CAP] %s already has %d/%d places — skipping",
                        category, cat_total, max_places_per_category,
                    )
                    continue

            for gtype in cfg["google_types"]:
                ck = f"{pt_name}::{category}::{gtype}"

                # ── Already collected this exact query? ────────────────────
                if ck in done:
                    log.debug("  [DONE] %s/%s", category, gtype)
                    continue

                # ── DB pre-check: enough places already in this area? ──────
                if skip_existing and not dry_run:
                    with engine.connect() as conn:
                        existing = _count_existing_in_db(
                            conn, pt_lat, pt_lng, cfg["radius"], category
                        )
                    if existing >= min_coverage:
                        log.info(
                            "  [DB-SKIP] %s/%s — %d places already within %dm",
                            category, gtype, existing, cfg["radius"],
                        )
                        done.add(ck)
                        _save_progress(done)
                        continue

                log.info(
                    "  → %s/%s  r=%dm  budget so far: %s",
                    category, gtype, cfg["radius"], budget.summary(),
                )

                if dry_run:
                    log.info("    [DRY-RUN] would call places_nearby")
                    done.add(ck)
                    continue

                # ── Call Google Places API ─────────────────────────────────
                raw_results, pages_used = _nearby_pages(
                    gmaps, pt_lat, pt_lng,
                    radius=cfg["radius"],
                    place_type=gtype,
                    paginate=paginate,
                )
                budget.add(pages_used)
                log.info("    ← %d results (%d page(s) · %s)", len(raw_results), pages_used, budget.summary())

                # ── Persist results ────────────────────────────────────────
                new_this_query = 0
                with engine.begin() as conn:
                    seen_in_batch: set[str] = set()   # dedup within this API response

                    for r in raw_results:
                        pid   = r.get("place_id", "")
                        name  = r.get("name", "")
                        types = r.get("types", [])
                        loc   = (r.get("geometry") or {}).get("location", {})
                        lat_v = loc.get("lat")
                        lng_v = loc.get("lng")

                        if not _in_sri_lanka(lat_v, lng_v):
                            total_skip += 1
                            continue
                        if r.get("business_status") == "CLOSED_PERMANENTLY":
                            total_skip += 1
                            continue

                        rating = r.get("rating")
                        if min_rating > 0 and (rating is None or rating < min_rating):
                            total_skip += 1
                            continue

                        cat, sub = _infer_category_subcategory(types, name)
                        if cat == "skip":
                            total_skip += 1
                            continue

                        # Dedup within this single API response
                        if pid and pid in seen_in_batch:
                            total_dupe += 1
                            continue
                        if pid:
                            seen_in_batch.add(pid)

                        photos = r.get("photos", [])
                        p_ref  = photos[0].get("photo_reference", "") if photos else ""
                        p_url  = _photo_url(p_ref, API_KEY) if p_ref else None
                        hours  = r.get("opening_hours") or {}

                        row = {
                            "google_place_id":    pid or None,
                            "name":               name,
                            "category":           cat,
                            "subcategory":        sub,
                            "lat":                lat_v,
                            "lng":                lng_v,
                            "address":            r.get("vicinity"),
                            "destination_name":   pt_name,
                            "rating":             rating,
                            "user_ratings_total": r.get("user_ratings_total"),
                            "price_level":        r.get("price_level"),
                            "photo_url":          p_url,
                            "business_status":    r.get("business_status"),
                            "open_now":           hours.get("open_now"),
                            "google_types":       ",".join(types),
                        }
                        if _upsert_place(conn, row):
                            new_this_query += 1
                            total_new += 1
                        else:
                            total_dupe += 1

                log.info(
                    "    ✓ %s/%s @ %s — %d new (total new=%d)",
                    category, gtype, pt_name, new_this_query, total_new,
                )
                done.add(ck)
                _save_progress(done)

                # ── Budget limit check ─────────────────────────────────────
                reason = budget.stop_reason()
                if reason:
                    log.warning("STOPPING: %s", reason)
                    return {
                        "new_rows": total_new,
                        "duplicates_skipped": total_dupe,
                        "invalid_skipped": total_skip,
                        "stopped_early": reason,
                    }

    return {
        "new_rows": total_new,
        "duplicates_skipped": total_dupe,
        "invalid_skipped": total_skip,
        "stopped_early": None,
    }


# ── Entry point ───────────────────────────────────────────────────────────────

def main():
    parser = argparse.ArgumentParser(
        description="Collect Sri Lanka places from Google Places API (cost-optimised)",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog="""
examples:
  # Safe first run — estimates only, zero API calls
  python scripts/collect_sri_lanka_places.py --dry-run

  # Cheapest real test: 1 city, 1 category (~3 requests, ~$0.10)
  python scripts/collect_sri_lanka_places.py --category emergency --point Colombo

  # Tier-1 cities only, attractions, no pagination
  python scripts/collect_sri_lanka_places.py --category attraction --tier 1 --first-page-only

  # All categories, tier-1 only, $5 budget cap
  python scripts/collect_sri_lanka_places.py --tier 1 --max-budget 5.00 --yes
        """,
    )
    parser.add_argument("--dry-run", action="store_true",
                        help="Print plan + cost estimate; no API calls, no DB writes")
    parser.add_argument("--category", choices=list(COLLECTION_CONFIG.keys()),
                        help="Collect only this category (default: all 8)")
    parser.add_argument("--point", metavar="NAME",
                        help="Collect only the coverage point matching this name")
    parser.add_argument("--tier", type=int, choices=[1, 2, 3], default=3,
                        help="Maximum priority tier to collect (1=major cities only, 3=all)")
    parser.add_argument("--reset-progress", action="store_true",
                        help="Ignore checkpoint and restart from scratch")
    parser.add_argument("--first-page-only", "--no-pagination", action="store_true",
                        help="Fetch first page only — never request page 2/3 (cheapest)")
    parser.add_argument("--min-rating", type=float, default=0.0,
                        help="Skip places below this rating (default: 0.0 = keep all)")
    # Cost-control flags
    parser.add_argument("--max-requests", type=int, default=None, metavar="N",
                        help="Hard stop after N API requests (0.032 USD each)")
    parser.add_argument("--max-budget", type=float, default=None, metavar="USD",
                        help="Hard stop when cumulative cost reaches this USD amount")
    parser.add_argument("--max-places-per-category", type=int, default=None, metavar="N",
                        help="Stop collecting a category once it has N places in DB")
    # DB pre-check
    parser.add_argument("--min-coverage", type=int, default=MIN_COVERAGE_DEFAULT, metavar="N",
                        help=f"Skip query if DB already has ≥N places in area (default {MIN_COVERAGE_DEFAULT})")
    parser.add_argument("--no-skip-existing", action="store_true",
                        help="Disable DB pre-check (re-query even if area already has data)")
    # Confirmation
    parser.add_argument("--yes", "-y", action="store_true",
                        help="Skip confirmation prompt (required for non-interactive use)")
    args = parser.parse_args()

    # ── Validate ──────────────────────────────────────────────────────────────
    if not args.dry_run and not API_KEY:
        log.error("GOOGLE_MAP_BACKEND_KEY is not set. Aborting.")
        sys.exit(1)

    # ── Build run parameters ──────────────────────────────────────────────────
    coverage = _build_coverage_points(max_tier=args.tier)
    if args.point:
        needle   = args.point.lower()
        coverage = [p for p in coverage if needle in p["name"].lower()]
        if not coverage:
            log.error("No coverage point matching %r", args.point)
            sys.exit(1)

    categories = [args.category] if args.category else list(COLLECTION_CONFIG.keys())
    paginate   = not args.first_page_only
    done       = set() if args.reset_progress else _load_progress()

    # ── Print header ──────────────────────────────────────────────────────────
    log.info("=" * 65)
    log.info("TravelLanka — Sri Lanka Places Collection (cost-optimised)")
    log.info("=" * 65)
    log.info("Coverage points   : %d (tier ≤ %d)", len(coverage), args.tier)
    log.info("Categories        : %s", ", ".join(categories))
    log.info("Pagination        : %s", "first page only" if not paginate else "adaptive (up to 3 pages)")
    log.info("Min rating filter : %s", args.min_rating or "none")
    log.info("DB pre-check      : %s (min_coverage=%d)", "disabled" if args.no_skip_existing else "enabled", args.min_coverage)
    log.info("Max requests      : %s", args.max_requests or "unlimited")
    log.info("Max budget        : %s", f"${args.max_budget:.2f}" if args.max_budget else "unlimited")
    log.info("Max places/cat    : %s", args.max_places_per_category or "unlimited")
    log.info("Dry run           : %s", args.dry_run)

    # ── Engine (skip entirely for dry-run) ───────────────────────────────────
    engine = None
    if not args.dry_run:
        engine = create_engine(DATABASE_URL)
        try:
            import app.models.place  # noqa: F401
            from app.core.db import Base
            Base.metadata.create_all(bind=engine)
            log.info("✓ places table ready")
        except Exception as exc:
            log.error("Could not connect to DB or create places table: %s", exc)
            log.error("Tip: run inside Docker with:")
            log.error("  docker exec travellanka_api python scripts/collect_sri_lanka_places.py <flags>")
            sys.exit(1)

    # ── Cost estimation ───────────────────────────────────────────────────────
    log.info("\nEstimating API usage …")

    if engine is not None:
        try:
            est = _estimate(coverage, categories, done, engine, args.min_coverage, paginate)
            db_skip_note = f"{est['db_skippable']} (area already has data)"
        except Exception:
            est = _estimate_no_db(coverage, categories, done, paginate)
            db_skip_note = "unknown (DB check failed)"
    else:
        est = _estimate_no_db(coverage, categories, done, paginate)
        db_skip_note = "unknown (dry-run, no DB)"

    log.info("=" * 65)
    log.info("  Total query slots     : %d", est["total_queries"])
    log.info("  Already completed     : %d (checkpoint)", est["already_done"])
    log.info("  DB pre-check skips    : %s", db_skip_note)
    log.info("  Queries to execute    : %d", est["remaining"])
    log.info("  Estimated API requests: ~%d (adaptive pagination)", est["est_requests"])
    log.info("  Estimated cost        : ~$%.2f USD", est["est_cost"])
    log.info("  Free tier remaining   : ~%d requests", max(0, 6250 - est["est_requests"]))
    log.info("=" * 65)

    if args.dry_run:
        log.info("[DRY-RUN] No API calls or DB writes.")
        log.info("")
        log.info("To run for real (inside Docker):")
        log.info("  docker exec travellanka_api python scripts/collect_sri_lanka_places.py --category emergency --point Colombo")
        log.info("")
        log.info("To run locally (DB must be reachable on localhost:5432):")
        log.info("  DATABASE_URL=postgresql+psycopg://travellanka:travellanka@localhost:5432/travellanka \\")
        log.info("    python scripts/collect_sri_lanka_places.py --category emergency --point Colombo")
        return

    # ── Confirm before spending money ─────────────────────────────────────────
    if est["est_cost"] > COST_WARN_THRESHOLD and not args.yes:
        log.warning(
            "Estimated cost $%.2f exceeds $%.2f threshold.",
            est["est_cost"], COST_WARN_THRESHOLD,
        )
        log.warning("Re-run with --yes to confirm, or use --max-budget to cap spending.")
        log.warning("Cheaper options:")
        log.warning("  --first-page-only       (cuts cost ~60%%)")
        log.warning("  --tier 1                (major cities only, ~%d points)", sum(1 for p in coverage if p["tier"] == 1))
        log.warning("  --category emergency    (3 types, cheap test)")
        log.warning("  --max-budget 1.00       (stops at $1)")
        sys.exit(0)

    if est["est_requests"] == 0:
        log.info("Nothing to collect — all queries are already done or covered by DB.")
        return

    # ── Run ───────────────────────────────────────────────────────────────────
    gmaps  = googlemaps.Client(key=API_KEY)
    budget = RequestBudget(
        max_requests=args.max_requests,
        max_budget=args.max_budget,
    )

    result = collect(
        gmaps=gmaps,
        engine=engine,
        coverage=coverage,
        categories=categories,
        budget=budget,
        paginate=paginate,
        dry_run=False,
        min_rating=args.min_rating,
        min_coverage=args.min_coverage,
        max_places_per_category=args.max_places_per_category,
        skip_existing=not args.no_skip_existing,
        reset_progress=args.reset_progress,
    )

    # ── Final report ──────────────────────────────────────────────────────────
    with engine.connect() as conn:
        db_total = conn.execute(text("SELECT COUNT(*) FROM places")).scalar()
        by_cat   = conn.execute(text("""
            SELECT category, COUNT(*) FROM places
            GROUP BY category ORDER BY COUNT(*) DESC
        """)).fetchall()

    log.info("\n" + "=" * 65)
    log.info("Collection complete!")
    log.info("  New rows inserted      : %d", result["new_rows"])
    log.info("  Duplicates skipped     : %d", result["duplicates_skipped"])
    log.info("  Invalid/filtered out   : %d", result["invalid_skipped"])
    log.info("  Total places in DB     : %d", db_total)
    log.info("  Actual API requests    : %d", budget.requests)
    log.info("  Actual cost            : $%.3f", budget.cost)
    if result.get("stopped_early"):
        log.info("  STOPPED EARLY          : %s", result["stopped_early"])
    log.info("\n  Breakdown by category:")
    for cat, cnt in by_cat:
        log.info("    %-22s %d", cat or "unknown", cnt)
    log.info("=" * 65)
    log.info("Next step: run upload_photos_to_s3.py to migrate photo URLs to S3.")


if __name__ == "__main__":
    main()
