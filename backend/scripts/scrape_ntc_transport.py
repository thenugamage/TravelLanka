"""
NTC Inter-Provincial Bus Fare Scraper
--------------------------------------
1. Fetches the NTC bus fares page to locate the inter-provincial PDF URL.
2. Downloads and parses the PDF with pdfplumber to extract route fare data.
3. Maps city names to MVP destination IDs.
4. Estimates travel duration from Haversine distance (PDF has fares only).
5. Upserts rows into the transport_edges table.

Run from the backend/ directory with the venv active:
    python scripts/scrape_ntc_transport.py [--dry-run]
"""

from __future__ import annotations

import argparse
import io
import json
import math
import os
import re
import sys
from typing import Optional
from urllib.parse import urljoin

import pdfplumber
import requests
from bs4 import BeautifulSoup
from dotenv import load_dotenv

load_dotenv()

# ── Constants ─────────────────────────────────────────────────────────────────

NTC_FARES_URL = "https://ntc.gov.lk/Bus_info/bus_fares.php"
NTC_BASE_URL  = "https://ntc.gov.lk"
PDF_KEYWORD   = "Inter Provincial"         # matches the relevant PDF link
HEADERS = {"User-Agent": "Mozilla/5.0 (TravelLanka Research Bot)"}

# ── MVP destination mapping ───────────────────────────────────────────────────
# Maps lowercase city name variants → (dest_id, lat, lng)
DEST_MAP: dict[str, tuple[int, float, float]] = {
    "colombo":        (1,  6.9271,  79.8612),
    "kandy":          (2,  7.2906,  80.6337),
    "ella":           (3,  6.8728,  81.0466),
    "nuwara eliya":   (4,  6.9497,  80.7891),
    "nuwaraeliya":    (4,  6.9497,  80.7891),
    "sigiriya":       (5,  7.9570,  80.7603),
    "galle":          (6,  6.0535,  80.2210),
    "mirissa":        (7,  5.9481,  80.4718),
    "yala":           (8,  6.3724,  81.5209),
    "ahungalla":      (10, 6.3167,  80.0167),
    "anuradhapura":   (11, 8.3114,  80.4037),
    "arugam bay":     (12, 6.8413,  81.8367),
    "arugambay":      (12, 6.8413,  81.8367),
    "dambulla":       (13, 7.8602,  80.6488),
    "dabulla":        (13, 7.8602,  80.6488),
    "hambantota":     (15, 6.1247,  81.1195),
    "hikkaduwa":      (16, 6.1390,  80.1037),
    "kalutara":       (17, 6.5854,  79.9607),
    "negombo":        (18, 7.2089,  79.8361),
    "polonnaruwa":    (20, 7.9403,  81.0188),
    "trincomalee":    (21, 8.5711,  81.2335),
    "trinco":         (21, 8.5711,  81.2335),
}

# Sinhala city names as they appear in the NTC PDF (with artifact cleanup applied)
SINHALA_DEST_MAP: dict[str, tuple[int, float, float]] = {
    "කොළඹ":           (1,  6.9271, 79.8612),
    "මහනුවර":         (2,  7.2906, 80.6337),
    "මහනුලර":         (2,  7.2906, 80.6337),  # PDF rendering variant
    "ඇල්ල":           (3,  6.8728, 81.0466),
    "නුවරඑළිය":       (4,  6.9497, 80.7891),
    "නුවර එළිය":      (4,  6.9497, 80.7891),
    "නුලරඑළිය":       (4,  6.9497, 80.7891),  # PDF rendering variant
    "සීගිරිය":        (5,  7.9570, 80.7603),
    "ගාල්ල":          (6,  6.0535, 80.2210),
    "මිරිස්ස":        (7,  5.9481, 80.4718),
    "කතරගම":          (8,  6.3724, 81.5209),  # closest hub for Yala
    "අහුංගල්ල":       (10, 6.3167, 80.0167),
    "අනුරාධපුරය":     (11, 8.3114, 80.4037),
    "දඹුල්ල":         (13, 7.8602, 80.6488),
    "හම්බන්තොට":      (15, 6.1247, 81.1195),
    "හම්බන්ඛතොට":     (15, 6.1247, 81.1195),  # PDF artifact variant
    "හික්කඩුව":       (16, 6.1390, 80.1037),
    "කළුතර":          (17, 6.5854, 79.9607),
    "මීගමුව":         (18, 7.2089, 79.8361),
    "මීගමුල":         (18, 7.2089, 79.8361),  # PDF rendering variant
    "පොළොන්නරුව":     (20, 7.9403, 81.0188),
    "ත්‍රිකුණාමලය":   (21, 8.5711, 81.2335),
    "ත්රිකුණාමලය":    (21, 8.5711, 81.2335),  # without ZWJ
    "ත්රිකුනාමලය":    (21, 8.5711, 81.2335),
    "ත්‍රිකුනාමලය":   (21, 8.5711, 81.2335),
}

# Average bus speed in Sri Lanka (km/h) — used to estimate duration from distance
AVG_BUS_SPEED_KMH = 42.0


# ── Helpers ───────────────────────────────────────────────────────────────────

def haversine(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """Returns distance in km between two lat/lng points."""
    R = 6371.0
    phi1, phi2 = math.radians(lat1), math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlam = math.radians(lon2 - lon1)
    a = math.sin(dphi / 2) ** 2 + math.cos(phi1) * math.cos(phi2) * math.sin(dlam / 2) ** 2
    return R * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def estimate_duration(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """Estimate travel duration in hours using Haversine + average bus speed."""
    dist = haversine(lat1, lon1, lat2, lon2)
    return round((dist / AVG_BUS_SPEED_KMH) + 0.25, 2)  # +15 min boarding buffer


def normalise(text: str) -> str:
    """Lowercase, strip, collapse spaces."""
    return re.sub(r"\s+", " ", text.lower().strip())


def clean_sinhala(text: str) -> str:
    """Strip PDF rendering artifacts from Sinhala text."""
    text = text.replace('‍', '')        # ZWJ
    text = text.replace('‌', '')        # ZWNJ
    text = text.replace(' ', ' ')         # non-breaking space
    text = text.replace('඼', 'ල')  # U+0DBC mistakenly encoded as ඼ in this PDF font; maps to ල (ල)
    text = text.lstrip('ඛ')             # U+0D9B (ඛ) artifact prefix on city names
    return re.sub(r"\s+", " ", text).strip()

def match_dest(raw: str) -> Optional[tuple[int, float, float]]:
    """Match a raw city string (Sinhala or English) to a known MVP destination."""
    # Try Sinhala map first (PDF is Sinhala-only)
    cleaned = clean_sinhala(raw)
    if cleaned in SINHALA_DEST_MAP:
        return SINHALA_DEST_MAP[cleaned]
    for name, info in SINHALA_DEST_MAP.items():
        if name in cleaned or cleaned in name:
            return info
    # English fallback
    key = normalise(raw)
    if key in DEST_MAP:
        return DEST_MAP[key]
    for name, info in DEST_MAP.items():
        if name in key or key in name:
            return info
    return None


# ── Step 1: find the PDF URL ──────────────────────────────────────────────────

def find_pdf_url() -> str:
    print("Fetching NTC fares page …")
    resp = requests.get(NTC_FARES_URL, headers=HEADERS, timeout=15)
    resp.raise_for_status()
    soup = BeautifulSoup(resp.text, "html.parser")
    for a in soup.find_all("a", href=True):
        href = a["href"]
        if PDF_KEYWORD.lower() in href.lower() and href.endswith(".pdf"):
            return urljoin(NTC_BASE_URL, href)
    raise RuntimeError(f"Could not find a PDF link containing '{PDF_KEYWORD}' on {NTC_FARES_URL}")


# ── Step 2: download & parse the PDF ─────────────────────────────────────────

def download_pdf(url: str) -> bytes:
    print(f"Downloading PDF: {url}")
    resp = requests.get(url, headers=HEADERS, timeout=30)
    resp.raise_for_status()
    print(f"  Downloaded {len(resp.content):,} bytes.")
    return resp.content


def parse_pdf(content: bytes) -> list[dict]:
    """
    Extracts fare rows from the inter-provincial PDF.
    Expected columns: Route No | From | To | Fare (LKR) or similar.
    Returns list of dicts with keys: from_raw, to_raw, fare_lkr, route_no.
    """
    records: list[dict] = []
    print("Parsing PDF …")

    with pdfplumber.open(io.BytesIO(content)) as pdf:
        for page_num, page in enumerate(pdf.pages, start=1):
            tables = page.extract_tables()
            if not tables:
                # Try plain text extraction as fallback
                text = page.extract_text() or ""
                _parse_text_fallback(text, records)
                continue

            for table in tables:
                if not table or len(table) < 2:
                    continue
                # Detect header row
                header = [str(c or "").lower().strip() for c in table[0]]
                from_col = _find_col(header, ["from", "origin", "departure"])
                to_col   = _find_col(header, ["to", "destination", "arrival"])
                fare_col = _find_col(header, ["fare", "amount", "lkr", "rs", "price"])
                route_col = _find_col(header, ["route", "no", "number"])

                if from_col is None or to_col is None:
                    # Try to infer from common Sri Lanka fare table pattern
                    from_col, to_col, fare_col = 1, 2, 3

                for row in table[1:]:
                    if not row or all(c is None or str(c).strip() == "" for c in row):
                        continue
                    try:
                        from_raw  = str(row[from_col] or "").strip()
                        to_raw    = str(row[to_col]   or "").strip()
                        fare_raw  = str(row[fare_col]  or "").strip() if fare_col is not None else ""
                        route_raw = str(row[route_col] or "").strip() if route_col is not None else ""

                        if not from_raw or not to_raw:
                            continue

                        # Parse fare — strip commas, currency symbols
                        fare_lkr = _parse_fare(fare_raw)

                        records.append({
                            "from_raw":  from_raw,
                            "to_raw":    to_raw,
                            "fare_lkr":  fare_lkr,
                            "route_no":  route_raw,
                        })
                    except (IndexError, ValueError):
                        continue

            print(f"  Page {page_num}: extracted {len(records)} raw rows so far.")

    print(f"Total raw rows extracted from PDF: {len(records)}")
    return records


def _find_col(header: list[str], keywords: list[str]) -> Optional[int]:
    for kw in keywords:
        for i, h in enumerate(header):
            if kw in h:
                return i
    return None


def _parse_fare(raw: str) -> Optional[float]:
    cleaned = re.sub(r"[^\d.]", "", raw)
    try:
        val = float(cleaned)
        return val if val > 0 else None
    except ValueError:
        return None


def _parse_text_fallback(text: str, records: list[dict]) -> None:
    """
    Tries to extract routes from plain text pages using regex patterns like:
    'Colombo - Kandy  350'  or  'Kandy to Colombo Rs.350'
    """
    pattern = re.compile(
        r"([A-Za-z\s]+?)\s*[-–to]+\s*([A-Za-z\s]+?)\s+(?:Rs\.?|LKR)?\s*(\d[\d,]*)",
        re.IGNORECASE,
    )
    for m in pattern.finditer(text):
        from_raw = m.group(1).strip()
        to_raw   = m.group(2).strip()
        fare_lkr = _parse_fare(m.group(3))
        if from_raw and to_raw:
            records.append({"from_raw": from_raw, "to_raw": to_raw,
                            "fare_lkr": fare_lkr, "route_no": ""})


# ── Step 3: map raw city names → MVP dest IDs ─────────────────────────────────

def build_edges(records: list[dict]) -> list[dict]:
    edges: list[dict] = []
    skipped = 0

    for r in records:
        from_info = match_dest(r["from_raw"])
        to_info   = match_dest(r["to_raw"])

        if from_info is None or to_info is None:
            skipped += 1
            continue

        from_id, from_lat, from_lng = from_info
        to_id,   to_lat,   to_lng   = to_info

        if from_id == to_id:
            continue

        fare    = r["fare_lkr"] or _fallback_fare(from_lat, from_lng, to_lat, to_lng)
        duration = estimate_duration(from_lat, from_lng, to_lat, to_lng)

        # Add both directions
        for f_id, f_lat, f_lng, t_id, t_lat, t_lng in [
            (from_id, from_lat, from_lng, to_id, to_lat, to_lng),
            (to_id, to_lat, to_lng, from_id, from_lat, from_lng),
        ]:
            edges.append({
                "from_destination_id": f_id,
                "to_destination_id":   t_id,
                "transport_type":      "bus",
                "duration_hours":      estimate_duration(f_lat, f_lng, t_lat, t_lng),
                "cost_lkr":            fare,
            })

    # Deduplicate: keep cheapest fare for each (from_id, to_id) pair
    best: dict[tuple, dict] = {}
    for e in edges:
        key = (e["from_destination_id"], e["to_destination_id"])
        if key not in best or (e["cost_lkr"] or 0) < (best[key]["cost_lkr"] or float("inf")):
            best[key] = e
    edges = list(best.values())

    unique_pairs = len(edges) // 2
    print(f"Mapped {unique_pairs} unique routes ({skipped} rows skipped — no MVP match).")
    return edges


def _fallback_fare(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    """Estimate fare from distance using NTC normal rate (~Rs.1.70/km + base)."""
    dist = haversine(lat1, lon1, lat2, lon2)
    return round(max(dist * 1.70 + 50, 150), 0)


# ── Step 4: seed into DB (optional) ──────────────────────────────────────────

def seed_to_db(edges: list[dict]) -> None:
    from sqlalchemy import create_engine, text

    db_url = os.getenv("DATABASE_URL")
    if not db_url:
        print("DATABASE_URL not set — skipping DB seed.")
        return

    engine = create_engine(db_url)
    scraped_ids = list({e["from_destination_id"] for e in edges} |
                       {e["to_destination_id"]   for e in edges})

    with engine.begin() as conn:
        # Remove existing bus edges between the destinations covered by this scrape
        conn.execute(
            text(
                "DELETE FROM transport_edges "
                "WHERE transport_type = 'bus' "
                "AND from_destination_id = ANY(:ids) "
                "AND to_destination_id   = ANY(:ids)"
            ),
            {"ids": scraped_ids},
        )

        for edge in edges:
            conn.execute(
                text(
                    "INSERT INTO transport_edges "
                    "(from_destination_id, to_destination_id, transport_type, "
                    " duration_hours, cost_lkr) "
                    "VALUES (:f, :t, :mode, :dur, :cost)"
                ),
                {
                    "f":    edge["from_destination_id"],
                    "t":    edge["to_destination_id"],
                    "mode": edge["transport_type"],
                    "dur":  edge["duration_hours"],
                    "cost": edge["cost_lkr"],
                },
            )

        total = conn.execute(text("SELECT COUNT(*) FROM transport_edges")).scalar()
        print(f"DB seeded. Total transport_edges now: {total}")


# ── Main ──────────────────────────────────────────────────────────────────────

def main() -> None:
    parser = argparse.ArgumentParser(description="NTC transport scraper")
    parser.add_argument("--dry-run", action="store_true",
                        help="Parse and print edges without writing to DB")
    parser.add_argument("--pdf", default=None,
                        help="Use a local PDF file instead of downloading")
    parser.add_argument("--out", default=None,
                        help="Save extracted edges to a JSON file")
    args = parser.parse_args()

    # Get PDF content
    if args.pdf:
        print(f"Using local PDF: {args.pdf}")
        with open(args.pdf, "rb") as f:
            content = f.read()
    else:
        pdf_url = find_pdf_url()
        content = download_pdf(pdf_url)

    # Parse
    raw_records = parse_pdf(content)
    edges = build_edges(raw_records)

    if not edges:
        print("No edges extracted. The PDF structure may have changed.")
        print("Run with --dry-run and inspect raw records above.")
        sys.exit(1)

    # Print summary
    print("\n--- Extracted edges ---")
    for e in edges:
        print(f"  {e['from_destination_id']:>2} -> {e['to_destination_id']:>2}  "
              f"bus  {e['duration_hours']:.1f}h  LKR {e['cost_lkr']:,.0f}")

    # Save to JSON if requested
    if args.out:
        with open(args.out, "w", encoding="utf-8") as f:
            json.dump(edges, f, indent=2)
        print(f"\nSaved {len(edges)} edges to {args.out}")

    # Seed DB
    if args.dry_run:
        print("\n[dry-run] DB not updated.")
    else:
        seed_to_db(edges)


if __name__ == "__main__":
    main()
