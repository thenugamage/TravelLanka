"""
populate_from_google.py
───────────────────────
Populates the database with real data from the Google Places API.

For every MVP destination this script:
  1. Searches for the destination itself → enriches destinations table
     (google_place_id, rating, photo_url, formatted_address, description)
  2. Searches "tourist attraction in {name} Sri Lanka" → populates attractions table
  3. Searches "hotel in {name} Sri Lanka" → populates hotels table

Run inside Docker:
    docker exec travellanka_api python scripts/populate_from_google.py

Run locally (with DATABASE_URL and GOOGLE_MAP_BACKEND_KEY set):
    python scripts/populate_from_google.py

NOTE: Photos are stored as Google Places photo URLs (requires API key in URL).
      They will be migrated to S3 in Step 3.
"""

import os
import sys
import time
import logging

import googlemaps
from sqlalchemy import create_engine, text
from sqlalchemy.orm import sessionmaker

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s  %(levelname)-7s %(message)s",
    datefmt="%H:%M:%S",
)
log = logging.getLogger(__name__)

# ── Config ────────────────────────────────────────────────────────────────────

DATABASE_URL = os.getenv(
    "DATABASE_URL",
    "postgresql+psycopg://travellanka:travellanka@db:5432/travellanka",
)
API_KEY = os.getenv("GOOGLE_MAP_BACKEND_KEY", "")

if not API_KEY:
    log.error("GOOGLE_MAP_BACKEND_KEY is not set. Aborting.")
    sys.exit(1)

# ── MVP destination name → DB id mapping ─────────────────────────────────────

MVP_DESTINATIONS = {
    "Colombo":       1,
    "Kandy":         2,
    "Ella":          3,
    "Nuwara Eliya":  4,
    "Sigiriya":      5,
    "Galle":         6,
    "Mirissa":       7,
    "Yala":          8,
    "Ahungalla":     10,
    "Anuradhapura":  11,
    "Arugam Bay":    12,
    "Dambulla":      13,
    "Hambantota":    15,
    "Hikkaduwa":     16,
    "Kalutara":      17,
    "Negombo":       18,
    "Polonnaruwa":   20,
    "Trincomalee":   21,
}

# Fields to request from Place Details (minimise billing)
DEST_FIELDS    = ["place_id", "name", "rating", "user_ratings_total",
                  "formatted_address", "editorial_summary", "photo",
                  "geometry", "business_status"]

HOTEL_FIELDS   = ["place_id", "name", "rating", "user_ratings_total",
                  "price_level", "formatted_address", "photo",
                  "geometry", "business_status", "website",
                  "international_phone_number"]

ATTRACT_FIELDS = ["place_id", "name", "rating", "user_ratings_total",
                  "formatted_address", "editorial_summary", "photo",
                  "geometry", "business_status", "website",
                  "opening_hours", "types"]

# How many hotels / attractions to store per destination
MAX_HOTELS_PER_DEST     = 5
MAX_ATTRACTS_PER_DEST   = 6

# Politeness delay between API calls (seconds)
CALL_DELAY = 0.3


# ── Helpers ───────────────────────────────────────────────────────────────────

def photo_url(photo_reference: str, max_width: int = 800) -> str:
    """Build a Google Places photo URL from a photo reference."""
    return (
        f"https://maps.googleapis.com/maps/api/place/photo"
        f"?maxwidth={max_width}&photoreference={photo_reference}&key={API_KEY}"
    )


def first_photo(place: dict) -> str | None:
    photos = place.get("photos", [])
    if photos:
        return photo_url(photos[0]["photo_reference"])
    return None


def text_search_ids(gmaps: googlemaps.Client, query: str, max_results: int) -> list[str]:
    """Return up to max_results place_ids from a Text Search query."""
    try:
        result = gmaps.places(query=query, language="en", region="LK")
        time.sleep(CALL_DELAY)
        places = result.get("results", [])[:max_results]
        return [p["place_id"] for p in places]
    except Exception as e:
        log.warning(f"  Text search failed for '{query}': {e}")
        return []


def place_details(gmaps: googlemaps.Client, place_id: str, fields: list[str]) -> dict | None:
    """Fetch Place Details for a given place_id."""
    try:
        result = gmaps.place(place_id=place_id, fields=fields, language="en")
        time.sleep(CALL_DELAY)
        return result.get("result", {})
    except Exception as e:
        log.warning(f"  Place details failed for {place_id}: {e}")
        return None


# ── Per-destination enrichment ────────────────────────────────────────────────

def enrich_destination(conn, gmaps: googlemaps.Client, name: str, dest_id: int):
    """Search for the destination itself and update the destinations row."""

    # Skip if already populated
    row = conn.execute(
        text("SELECT google_place_id FROM destinations WHERE id = :id"),
        {"id": dest_id},
    ).fetchone()

    if row and row[0]:
        log.info(f"  [SKIP] {name} already has google_place_id")
        return

    log.info(f"  Searching destination: {name} Sri Lanka")
    ids = text_search_ids(gmaps, f"{name} Sri Lanka", max_results=1)
    if not ids:
        log.warning(f"  No result for destination: {name}")
        return

    p = place_details(gmaps, ids[0], DEST_FIELDS)
    if not p:
        return

    description = (p.get("editorial_summary") or {}).get("overview")
    lat = (p.get("geometry") or {}).get("location", {}).get("lat")
    lng = (p.get("geometry") or {}).get("location", {}).get("lng")

    conn.execute(
        text("""
            UPDATE destinations SET
                google_place_id   = :pid,
                rating            = :rating,
                user_ratings_total= :urt,
                formatted_address = :addr,
                description       = :desc,
                photo_url         = :photo,
                lat               = COALESCE(:lat, lat),
                lng               = COALESCE(:lng, lng)
            WHERE id = :id
        """),
        {
            "pid":    ids[0],
            "rating": p.get("rating"),
            "urt":    p.get("user_ratings_total"),
            "addr":   p.get("formatted_address"),
            "desc":   description,
            "photo":  first_photo(p),
            "lat":    lat,
            "lng":    lng,
            "id":     dest_id,
        },
    )
    log.info(f"  ✅ Updated destination: {name}  (rating={p.get('rating')})")


def populate_hotels(conn, gmaps: googlemaps.Client, name: str, dest_id: int):
    """Search for hotels in the destination and insert new rows."""

    existing = conn.execute(
        text("SELECT COUNT(*) FROM hotels WHERE destination_id = :id"),
        {"id": dest_id},
    ).scalar()

    if existing and existing >= MAX_HOTELS_PER_DEST:
        log.info(f"  [SKIP] Hotels for {name} already populated ({existing} rows)")
        return

    log.info(f"  Searching hotels: {name} Sri Lanka")
    ids = text_search_ids(
        gmaps,
        f"hotel in {name} Sri Lanka",
        max_results=MAX_HOTELS_PER_DEST,
    )

    inserted = 0
    for pid in ids:
        # Skip duplicates
        dup = conn.execute(
            text("SELECT id FROM hotels WHERE google_place_id = :pid"),
            {"pid": pid},
        ).fetchone()
        if dup:
            continue

        p = place_details(gmaps, pid, HOTEL_FIELDS)
        if not p:
            continue

        price_level = p.get("price_level")
        # Estimate LKR price from price_level (rough Sri Lanka hotel ranges)
        price_map = {0: 2500.0, 1: 4000.0, 2: 8000.0, 3: 15000.0, 4: 30000.0}
        price_lkr = price_map.get(price_level, 6000.0)  # default 6000 if unknown

        lat = (p.get("geometry") or {}).get("location", {}).get("lat")
        lng = (p.get("geometry") or {}).get("location", {}).get("lng")

        conn.execute(
            text("""
                INSERT INTO hotels
                  (destination_id, google_place_id, name, address, rating,
                   user_ratings_total, price_level, price_per_night_lkr,
                   photo_url, business_status, website, phone, lat, lng)
                VALUES
                  (:did, :pid, :name, :addr, :rating,
                   :urt, :pl, :price_lkr,
                   :photo, :status, :web, :phone, :lat, :lng)
                ON CONFLICT (google_place_id) DO NOTHING
            """),
            {
                "did":       dest_id,
                "pid":       pid,
                "name":      p.get("name", "Unknown Hotel"),
                "addr":      p.get("formatted_address"),
                "rating":    p.get("rating"),
                "urt":       p.get("user_ratings_total"),
                "pl":        price_level,
                "price_lkr": price_lkr,
                "photo":     first_photo(p),
                "status":    p.get("business_status"),
                "web":       p.get("website"),
                "phone":     p.get("international_phone_number"),
                "lat":       lat,
                "lng":       lng,
            },
        )
        inserted += 1
        log.info(f"    + Hotel: {p.get('name')}  (rating={p.get('rating')}, ~{price_lkr:.0f} LKR/night)")

    log.info(f"  ✅ Hotels for {name}: inserted {inserted} new rows")


def populate_attractions(conn, gmaps: googlemaps.Client, name: str, dest_id: int):
    """Search for tourist attractions in the destination and insert new rows."""

    existing = conn.execute(
        text("SELECT COUNT(*) FROM attractions WHERE destination_id = :id"),
        {"id": dest_id},
    ).scalar()

    if existing and existing >= MAX_ATTRACTS_PER_DEST:
        log.info(f"  [SKIP] Attractions for {name} already populated ({existing} rows)")
        return

    log.info(f"  Searching attractions: {name} Sri Lanka")
    ids = text_search_ids(
        gmaps,
        f"tourist attraction in {name} Sri Lanka",
        max_results=MAX_ATTRACTS_PER_DEST,
    )

    inserted = 0
    for pid in ids:
        dup = conn.execute(
            text("SELECT id FROM attractions WHERE google_place_id = :pid"),
            {"pid": pid},
        ).fetchone()
        if dup:
            continue

        p = place_details(gmaps, pid, ATTRACT_FIELDS)
        if not p:
            continue

        # Map Google types to our category string
        types = p.get("types", [])
        skip_types = {"point_of_interest", "establishment", "food", "store"}
        cats = [t.replace("_", " ") for t in types if t not in skip_types]
        category = ", ".join(cats[:3]) if cats else "attraction"

        lat = (p.get("geometry") or {}).get("location", {}).get("lat")
        lng = (p.get("geometry") or {}).get("location", {}).get("lng")
        description = (p.get("editorial_summary") or {}).get("overview")

        opening_hours_obj  = p.get("opening_hours", {})
        opening_hours_text = None
        if opening_hours_obj:
            weekday = opening_hours_obj.get("weekday_text", [])
            opening_hours_text = " | ".join(weekday) if weekday else None

        # Rough popularity from total ratings (normalised 0-1, cap at 50,000)
        urt = p.get("user_ratings_total") or 0
        popularity = min(urt / 50000.0, 1.0)

        conn.execute(
            text("""
                INSERT INTO attractions
                  (destination_id, google_place_id, name, category, description,
                   lat, lng, address, rating, user_ratings_total,
                   photo_url, open_now, opening_hours_text,
                   business_status, popularity, website)
                VALUES
                  (:did, :pid, :name, :cat, :desc,
                   :lat, :lng, :addr, :rating, :urt,
                   :photo, :open_now, :oht,
                   :status, :pop, :web)
                ON CONFLICT (google_place_id) DO NOTHING
            """),
            {
                "did":     dest_id,
                "pid":     pid,
                "name":    p.get("name", "Unknown Attraction"),
                "cat":     category,
                "desc":    description,
                "lat":     lat,
                "lng":     lng,
                "addr":    p.get("formatted_address"),
                "rating":  p.get("rating"),
                "urt":     urt or None,
                "photo":   first_photo(p),
                "open_now": opening_hours_obj.get("open_now") if opening_hours_obj else None,
                "oht":     opening_hours_text,
                "status":  p.get("business_status"),
                "pop":     popularity if urt else None,
                "web":     p.get("website"),
            },
        )
        inserted += 1
        log.info(f"    + Attraction: {p.get('name')}  (rating={p.get('rating')}, types={cats[:2]})")

    log.info(f"  ✅ Attractions for {name}: inserted {inserted} new rows")


# ── Main ──────────────────────────────────────────────────────────────────────

def main():
    log.info("=" * 60)
    log.info("TravelLanka — Google Places Population Script")
    log.info("=" * 60)

    gmaps  = googlemaps.Client(key=API_KEY)
    engine = create_engine(DATABASE_URL)

    total_dests = len(MVP_DESTINATIONS)
    for i, (name, dest_id) in enumerate(MVP_DESTINATIONS.items(), start=1):
        log.info(f"\n[{i}/{total_dests}] Processing: {name}  (DB id={dest_id})")
        with engine.begin() as conn:
            enrich_destination(conn, gmaps, name, dest_id)
            populate_hotels(conn, gmaps, name, dest_id)
            populate_attractions(conn, gmaps, name, dest_id)

    # Print final summary
    with engine.connect() as conn:
        d_count  = conn.execute(text("SELECT COUNT(*) FROM destinations WHERE google_place_id IS NOT NULL")).scalar()
        h_count  = conn.execute(text("SELECT COUNT(*) FROM hotels")).scalar()
        a_count  = conn.execute(text("SELECT COUNT(*) FROM attractions")).scalar()

    log.info("\n" + "=" * 60)
    log.info("Population complete!")
    log.info(f"  Destinations enriched : {d_count}/{total_dests}")
    log.info(f"  Hotels inserted       : {h_count}")
    log.info(f"  Attractions inserted  : {a_count}")
    log.info("=" * 60)
    log.info("NOTE: Photo URLs are Google proxy links (API key embedded).")
    log.info("      Run the S3 upload script (Step 3) to move them to S3.")


if __name__ == "__main__":
    main()
