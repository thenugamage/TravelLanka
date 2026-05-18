"""
sync_hotels.py  —  run once to replace hotels.json with live DB data.

    pip install psycopg2-binary
    python sync_hotels.py
"""

import json
import sys
import urllib.parse
from collections import Counter, defaultdict
from pathlib import Path

# ── DB connection (edit only if your credentials change) ──────────────────────
DATABASE_URL = (
    "postgresql://postgres:TravelLankaDB123"
    "@travellanka-db.cp6e6o6uopz9.ap-south-1.rds.amazonaws.com"
    ":5432/travellanka_db"
)
CERT_FILE = Path(__file__).resolve().parent.parent / "backend" / "global-bundle.pem"
SSL_MODE  = "verify-full"

# ── Mappings ──────────────────────────────────────────────────────────────────
_LEVEL_TO_TYPE = {0: "budget", 1: "budget", 2: "mid-range", 3: "luxury", 4: "luxury"}
_TYPE_TO_PRICE = {"budget": 4500.0, "mid-range": 9000.0, "luxury": 35000.0}

def _type(price_level):
    return _LEVEL_TO_TYPE.get(price_level, "mid-range")

def _make_id(destination, index):
    return destination[:3].lower().replace(" ", "") + f"_{index:03d}"

# ── Connect ───────────────────────────────────────────────────────────────────
try:
    import psycopg2
except ImportError:
    print("Run:  pip install psycopg2-binary")
    sys.exit(1)

p = urllib.parse.urlparse(DATABASE_URL)

kwargs = {
    "host":            p.hostname,
    "port":            p.port or 5432,
    "dbname":          p.path.lstrip("/"),
    "user":            p.username,
    "password":        p.password,
    "connect_timeout": 15,
    "sslmode":         SSL_MODE,
    "sslrootcert":     str(CERT_FILE),
}

print("Connecting to database ...")
try:
    conn = psycopg2.connect(**kwargs)
except Exception as e:
    print(f"Connection failed: {e}")
    sys.exit(1)

# ── Query ─────────────────────────────────────────────────────────────────────
cur = conn.cursor()
cur.execute("""
    SELECT h.id, d.name, h.name, h.price_level,
           h.price_per_night_lkr, h.rating, h.lat, h.lng, h.photo_url
    FROM   hotels h
    JOIN   destinations d ON d.id = h.destination_id
    WHERE  (h.business_status IS NULL OR h.business_status = 'OPERATIONAL')
      AND  h.name IS NOT NULL
      AND  h.lat  IS NOT NULL
      AND  h.lng  IS NOT NULL
    ORDER  BY d.name, h.rating DESC NULLS LAST
""")
rows = cur.fetchall()
cur.close()
conn.close()

print(f"Fetched {len(rows)} hotels from database.")

if not rows:
    print("No hotels returned — hotels.json was NOT changed.")
    sys.exit(1)

# ── Convert ───────────────────────────────────────────────────────────────────
counters = defaultdict(int)
hotels = []

for (_, destination, name, price_level, price_per_night, rating, lat, lng, photo_url) in rows:
    htype = _type(price_level)
    price = float(price_per_night) if price_per_night else _TYPE_TO_PRICE[htype]
    counters[destination] += 1
    hotels.append({
        "id":                  _make_id(destination, counters[destination]),
        "destination":         destination,
        "name":                name,
        "type":                htype,
        "price_per_night_lkr": round(price, 2),
        "rating":              round(float(rating), 1) if rating else 3.5,
        "lat":                 lat,
        "lng":                 lng,
        "photo_url":           photo_url or "",
        "amenities":           [],
    })

# ── Write ─────────────────────────────────────────────────────────────────────
output = Path(__file__).parent / "hotels.json"
output.write_text(json.dumps(hotels, indent=2, ensure_ascii=False), encoding="utf-8")

counts = Counter(h["destination"] for h in hotels)
types  = Counter(h["type"]        for h in hotels)
print(f"\nWritten {len(hotels)} hotels to hotels.json")
print(f"budget={types['budget']}  mid-range={types['mid-range']}  luxury={types['luxury']}\n")
for dest, n in sorted(counts.items()):
    print(f"  {dest:<25} {n}")
