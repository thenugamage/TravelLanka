"""
populate_more_from_google.py
──────────────────────────────
Populates the database with additional destinations to hit the >50 target.
Uses Google Places API for real data, attractions, and hotels.

Run inside Docker:
    docker exec travellanka_api python scripts/populate_more_from_google.py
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

# List of new destinations to hit 50 scale. (27+ new destinations)
NEW_DESTINATIONS = [
    "Jaffna", "Bentota", "Unawatuna", "Matara", "Tangalle",
    "Weligama", "Ahangama", "Midigama", "Mount Lavinia", "Beruwala",
    "Pasikudah", "Batticaloa", "Nilaveli", "Habarana", "Kataragama",
    "Pinnawala", "Haputale", "Badulla", "Bandarawela", "Kitulgala",
    "Arugam Bay", "Adams Peak", "Sinharaja", "Dikwella", "Hiriketiya",
    "Wilpattu", "Udawalawe", "Mannar", "Kalpitiya", "Matale", 
    "Gampaha", "Kurunegala", "Nainativu", "Delft Island", "Koggala"
]

DEST_FIELDS    = ["place_id", "name", "rating", "user_ratings_total",
                  "formatted_address", "editorial_summary", "photo",
                  "geometry", "business_status"]

HOTEL_FIELDS   = ["place_id", "name", "rating", "user_ratings_total",
                  "price_level", "formatted_address", "photo",
                  "geometry", "business_status", "website",
                  "international_phone_number"]

ATTRACT_FIELDS = ["place_id", "name", "rating", "user_ratings_total",
                  "formatted_address", "editorial_summary", "photo",
                  "geometry", "business_status", "website"]

MAX_HOTELS_PER_DEST     = 5
MAX_ATTRACTS_PER_DEST   = 6
CALL_DELAY = 0.3

# ── Helpers ───────────────────────────────────────────────────────────────────

def photo_url(photo_reference: str, max_width: int = 800) -> str:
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
    try:
        result = gmaps.places(query=query, language="en", region="LK")
        time.sleep(CALL_DELAY)
        places = result.get("results", [])[:max_results]
        return [p["place_id"] for p in places]
    except Exception as e:
        log.warning(f"  Text search failed for '{query}': {e}")
        return []

def place_details(gmaps: googlemaps.Client, place_id: str, fields: list[str]) -> dict | None:
    try:
        result = gmaps.place(place_id=place_id, fields=fields, language="en")
        time.sleep(CALL_DELAY)
        return result.get("result", {})
    except Exception as e:
        log.warning(f"  Place details failed for {place_id}: {e}")
        return None

# ── Processing ────────────────────────────────────────────────────────────────

def get_or_create_destination(conn, gmaps: googlemaps.Client, name: str) -> int | None:
    """Find the destination in DB or create it using Google Search data. Returns the DB ID."""
    
    # Check if exists by name
    row = conn.execute(
        text("SELECT id FROM destinations WHERE name = :name"),
        {"name": name},
    ).fetchone()

    if row:
        dest_id = row[0]
        log.info(f"  [SKIP] Destination '{name}' already exists (ID: {dest_id}). Proceeding to enrich.")
        return dest_id

    log.info(f"  Searching new destination: {name} Sri Lanka")
    ids = text_search_ids(gmaps, f"{name} Sri Lanka", max_results=1)
    if not ids:
        log.warning(f"  No result for destination: {name}")
        return None

    pid = ids[0]
    # Check if exists by google_place_id
    row_by_pid = conn.execute(
        text("SELECT id FROM destinations WHERE google_place_id = :pid"),
        {"pid": pid},
    ).fetchone()

    if row_by_pid:
        return row_by_pid[0]

    p = place_details(gmaps, pid, DEST_FIELDS)
    if not p:
        return None

    description = (p.get("editorial_summary") or {}).get("overview")
    lat = (p.get("geometry") or {}).get("location", {}).get("lat") or 0.0
    lng = (p.get("geometry") or {}).get("location", {}).get("lng") or 0.0

    # Insert into destinations
    res = conn.execute(
        text("""
            INSERT INTO destinations
                (name, region, lat, lng, tags, google_place_id, rating, user_ratings_total,
                 formatted_address, description, photo_url)
            VALUES
                (:name, :region, :lat, :lng, :tags, :pid, :rating, :urt,
                 :addr, :desc, :photo)
            RETURNING id
        """),
        {
            "name": name,
            "region": "Sri Lanka", # generic placeholder for non-null
            "lat": lat,
            "lng": lng,
            "tags": "new",         # generic placeholder for non-null
            "pid": pid,
            "rating": p.get("rating"),
            "urt": p.get("user_ratings_total"),
            "addr": p.get("formatted_address"),
            "desc": description,
            "photo": first_photo(p)
        }
    )
    dest_id = res.scalar()
    log.info(f"  ✅ Inserted new destination: {name} (ID: {dest_id})")
    return dest_id


def populate_hotels(conn, gmaps: googlemaps.Client, name: str, dest_id: int):
    existing = conn.execute(
        text("SELECT COUNT(*) FROM hotels WHERE destination_id = :id"),
        {"id": dest_id},
    ).scalar()

    if existing and existing >= MAX_HOTELS_PER_DEST:
        log.info(f"  [SKIP] Hotels for {name} already populated ({existing} rows)")
        return

    log.info(f"  Searching hotels: {name} Sri Lanka")
    ids = text_search_ids(gmaps, f"hotel in {name} Sri Lanka", max_results=MAX_HOTELS_PER_DEST)

    inserted = 0
    for pid in ids:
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
        price_map = {0: 2500.0, 1: 4000.0, 2: 8000.0, 3: 15000.0, 4: 30000.0}
        price_lkr = price_map.get(price_level, 6000.0)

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
        log.info(f"    + Hotel: {p.get('name')} (~{price_lkr:.0f} LKR)")

    log.info(f"  ✅ Hotels for {name}: inserted {inserted} new rows")


def populate_attractions(conn, gmaps: googlemaps.Client, name: str, dest_id: int):
    existing = conn.execute(
        text("SELECT COUNT(*) FROM attractions WHERE destination_id = :id"),
        {"id": dest_id},
    ).scalar()

    if existing and existing >= MAX_ATTRACTS_PER_DEST:
        log.info(f"  [SKIP] Attractions for {name} already populated ({existing} rows)")
        return

    log.info(f"  Searching attractions: {name} Sri Lanka")
    ids = text_search_ids(gmaps, f"tourist attraction in {name} Sri Lanka", max_results=MAX_ATTRACTS_PER_DEST)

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

        urt = p.get("user_ratings_total") or 0
        popularity = min(urt / 50000.0, 1.0)
        
        # Estimate entry fee logic (500 to 2000 LKR average)
        # Nature or specific categories might have standard fees
        entry_fee_lkr = 1000.0 if popularity > 0.05 else 500.0

        conn.execute(
            text("""
                INSERT INTO attractions
                  (destination_id, google_place_id, name, category, description,
                   lat, lng, address, rating, user_ratings_total,
                   photo_url, open_now, opening_hours_text,
                   business_status, popularity, website, entry_fee_lkr)
                VALUES
                  (:did, :pid, :name, :cat, :desc,
                   :lat, :lng, :addr, :rating, :urt,
                   :photo, :open_now, :oht,
                   :status, :pop, :web, :entry_fee_lkr)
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
                "entry_fee_lkr": entry_fee_lkr
            },
        )
        inserted += 1
        log.info(f"    + Attraction: {p.get('name')} ")

    log.info(f"  ✅ Attractions for {name}: inserted {inserted} new rows")

# ── Main ──────────────────────────────────────────────────────────────────────

def main():
    log.info("=" * 60)
    log.info("TravelLanka — Extended Population Script (50+ Destinations)")
    log.info("=" * 60)

    gmaps  = googlemaps.Client(key=API_KEY)
    engine = create_engine(DATABASE_URL)

    total_dests = len(NEW_DESTINATIONS)
    for i, name in enumerate(NEW_DESTINATIONS, start=1):
        log.info(f"\n[{i}/{total_dests}] Processing: {name}")
        with engine.begin() as conn:
            dest_id = get_or_create_destination(conn, gmaps, name)
            if dest_id:
                populate_hotels(conn, gmaps, name, dest_id)
                populate_attractions(conn, gmaps, name, dest_id)

    with engine.connect() as conn:
        d_count  = conn.execute(text("SELECT COUNT(*) FROM destinations")).scalar()
        h_count  = conn.execute(text("SELECT COUNT(*) FROM hotels")).scalar()
        a_count  = conn.execute(text("SELECT COUNT(*) FROM attractions")).scalar()

    log.info("\n" + "=" * 60)
    log.info("Extended Population complete!")
    log.info(f"  Total Destinations in DB : {d_count}")
    log.info(f"  Total Hotels in DB       : {h_count}")
    log.info(f"  Total Attractions in DB  : {a_count}")
    log.info("=" * 60)

if __name__ == "__main__":
    main()
