"""
One-time import script: reads all bus timetable Excel files and outputs
backend/data/bus_schedules.json, which seed_bus_schedules.py loads on startup.

Run from project root (outside Docker):
  python backend/scripts/import_bus_schedules.py
"""
import json
import os
import re
import sys
from pathlib import Path

try:
    import openpyxl
except ImportError:
    sys.exit("openpyxl not installed. Run: pip install openpyxl")

# ── Paths ────────────────────────────────────────────────────────────────────
ROOT = Path(__file__).resolve().parents[2]
DATA_DIR = ROOT / "bus time tables data"
OUT_FILE = ROOT / "backend" / "data" / "bus_schedules.json"

# ── Files / sheets to skip ───────────────────────────────────────────────────
SKIP_FILES = {
    # Old merged-header format — duplicated by better-structured files
    "Anuradhapura_Colombo_Translated.xlsx",
    "Avissawella_Kandy_Translated.xlsx",
    "Balangoda_Colombo_Translated.xlsx",
    "Batticaloa_Colombo_Translated.xlsx",
    "Batticaloa_Jaffna_Translated.xlsx",
    "Colombo_Embilipitiya_Translated.xlsx",
    "Deniyaya_Akuressa_Colombo_Translated.xlsx",
    "Embilipitiya_Colombo_Translated.xlsx",
    "Kurunegala_Anuradhapura_Translated.xlsx",
    "Monaragala_Colombo_Translated.xlsx",
    "NuwaraEliya_Welimada_Colombo_Translated.xlsx",
    "Trincomalee_End_Translated.xlsx",
    "Trincomalee_Vauniya_Translated.xlsx",
    # Cross-folder duplicates — using the more detailed version
    "Panadura_Kandy_Translated_Timetable.xlsx",
    "Galle_Bandarawela_Ampara_Translated_Timetable.xlsx",
    "Tangalle_Colombo_Translated_Timetable.xlsx",
    "Kandy_Vavuniya_Translated_Timetable.xlsx",
    "Jaffna_Colombo_Translated_Timetable.xlsx",
    "Badulla_Colombo_99_Series_Translated.xlsx",
    # Operator-rotation / midnight cards — not passenger schedules
    "Anuradhapura_Colombo_4_3_Midnight_Translated.xlsx",
    "Chilaw_Colombo_4_11_Midnight_Translated.xlsx",
    "Kuliyapitiya_Colombo_Midnight_2025_Translated.xlsx",
    "Vavuniya_87_2_Midnight_Translated.xlsx",
    "Vavuniya_Colombo_87_2_2025_Translated.xlsx",
    # Non-tourist / very local routes
    "Mathugama_Kalawana_482_Translated.xlsx",
    "Embilipitiya_Beliatta_493_1_Translated.xlsx",
    "Embilipitiya_Weheragala_Translated_Timetable.xlsx",
    "Route_218_2_Translated_Timetable.xlsx",
    "Embilipitiya_Matara_Translated_Timetable.xlsx",
    "Galle_Negombo_Kandy_Translated.xlsx",
    "Matara_Moratuwa_Campus_Translated.xlsx",
    # Exact duplicate within same folder
    "Trincomalee_Side_88_2_Translated trinco end.xlsx",
}

SKIP_SHEET_KEYWORDS = {
    "route information", "route info", "route-summary", "route summary",
    "bus-shift-plan", "bus-rotation", "driver-rotation", "bus rotation",
    "driver rotation", "extended-schedule", "extended-timetable",
    "additional services", "additional service", "shift plan",
    "route details", "bus stops", "bus stop",
}


def _skip_sheet(name: str) -> bool:
    low = name.lower()
    return any(kw in low for kw in SKIP_SHEET_KEYWORDS)


def _folder_class(path: Path) -> str:
    parts = [p.lower() for p in path.parts]
    if any("expressway" in p for p in parts):
        return "Expressway"
    if any("luxury" in p and "semi" not in p for p in parts):
        return "Luxury"
    if any("semi" in p for p in parts):
        return "Semi Luxury"
    return "Normal"


def _extract_city(text: str) -> str | None:
    """Pull city name from 'Departure (Galle)' or 'Arrival (Kandy)'."""
    if not text:
        return None
    m = re.search(r"\(([^)]+)\)", str(text))
    return m.group(1).strip() if m else None


def _parse_direction(sheet_name: str):
    """'Galle to Colombo' or 'Galle-Colombo' → ('Galle', 'Colombo')."""
    name = sheet_name.strip()
    m = re.match(r"^(.+?)\s+to\s+(.+)$", name, re.IGNORECASE)
    if m:
        return m.group(1).strip(), m.group(2).strip()
    # dash-separated sheet names
    if "-" in name and name.count("-") == 1:
        parts = name.split("-", 1)
        return parts[0].strip(), parts[1].strip()
    return None, None


def _fmt_time(val) -> str | None:
    """Normalise a cell value to 'HH:MM' or return None."""
    if val is None:
        return None
    s = str(val).strip()
    # Handle datetime objects stored in xlsx
    if hasattr(val, "hour"):
        return f"{val.hour:02d}:{val.minute:02d}"
    m = re.match(r"^(\d{1,2}):(\d{2})", s)
    if m:
        return f"{int(m.group(1)):02d}:{m.group(2)}"
    return None


def _is_time(val) -> bool:
    return _fmt_time(val) is not None


def _get_route_info(wb: openpyxl.Workbook) -> dict:
    """Pull route_no, route_name, duration_hours from info/summary sheets."""
    info: dict = {}
    for sname in wb.sheetnames:
        low = sname.lower()
        if "route information" in low or "route info" in low or "route-summary" in low or "route summary" in low:
            ws = wb[sname]
            for row in ws.iter_rows(min_row=1, values_only=True):
                key = str(row[0] or "").lower().strip()
                val = str(row[1] or "").strip() if len(row) > 1 else ""
                if not val or val == "None":
                    continue
                if "route number" in key or "route no" in key:
                    info["route_no"] = val
                elif key == "route" and "route_name" not in info:
                    info["route_name"] = val
                elif "travel time" in key or "running time" in key:
                    # Parse "4 Hours 10 Minutes" → 4.17
                    h = re.search(r"(\d+)\s*hour", val, re.I)
                    mn = re.search(r"(\d+)\s*min", val, re.I)
                    hrs = int(h.group(1)) if h else 0
                    mins = int(mn.group(1)) if mn else 0
                    if hrs or mins:
                        info["duration_hours"] = round(hrs + mins / 60, 2)
                elif "distance" in key:
                    info["distance_km"] = val
    return info


def _parse_dual_sheet(ws, default_class: str, route_info: dict) -> list[dict]:
    """
    Handle separate directional sheets:
      Row 1 = headers.  Col[0] = identifier (Run No / Bus No / Service).
      Remaining cols = stop times, first = departure city, last = arrival city.
    """
    rows = list(ws.iter_rows(values_only=True))
    if not rows:
        return []

    headers = [str(h or "").strip() for h in rows[0]]
    if not headers:
        return []

    # Detect service_class column
    svc_col = next(
        (i for i, h in enumerate(headers) if "service type" in h.lower() or "service class" in h.lower()),
        None,
    )

    # Find departure and arrival columns explicitly named
    dep_col = next(
        (i for i, h in enumerate(headers) if "departure" in h.lower()), None
    )
    arr_col = next(
        (i for i, h in enumerate(headers) if "arrival" in h.lower()), None
    )

    # via_stops: named columns that are intermediate cities
    stop_keywords = {"departure", "arrival", "bus no", "service", "run no",
                     "permit", "ntc", "license", "operator", "route no",
                     "type", "via", "note", "special", "destination",
                     "starting point", "origin", "rotation"}

    def _is_stop_col(h: str) -> bool:
        low = h.lower()
        return not any(kw in low for kw in stop_keywords) and len(h) > 1

    # Determine from_city, to_city, dep_col, arr_col from column headers
    from_city = _extract_city(headers[dep_col]) if dep_col is not None else None
    to_city = _extract_city(headers[arr_col]) if arr_col is not None else None

    # If dep/arr not found explicitly, fall back to col[1] / col[-1]
    if dep_col is None:
        dep_col = 1
    if arr_col is None:
        arr_col = len(headers) - 1

    # Intermediate stops
    via_cols = [
        headers[i]
        for i in range(dep_col + 1, arr_col)
        if _is_stop_col(headers[i])
    ]

    results = []
    for row in rows[1:]:
        if len(row) <= arr_col:
            continue
        dep = _fmt_time(row[dep_col])
        if not dep:
            continue
        arr = _fmt_time(row[arr_col])

        svc = default_class
        if svc_col is not None and row[svc_col]:
            svc = str(row[svc_col]).strip()

        operator = None
        # First column is usually bus/service identifier
        if row[0]:
            raw = str(row[0]).strip()
            if raw and raw.lower() not in {"sltb", "none", "nan"}:
                operator = raw

        results.append({
            "from_city": from_city,
            "to_city": to_city,
            "departure_time": dep,
            "arrival_time": arr,
            "service_class": svc,
            "operator": operator,
            "via_stops": json.dumps(via_cols) if via_cols else None,
            "route_no": route_info.get("route_no"),
            "route_name": route_info.get("route_name"),
            "duration_hours": route_info.get("duration_hours"),
            "day_type": "all",
        })
    return results


def _parse_expressway_sheet(ws, default_class: str, route_info: dict) -> list[dict]:
    """
    Single sheet with both directions side by side.
    Detects the split point by finding a second 'Departure' column.
    """
    rows = list(ws.iter_rows(values_only=True))
    if not rows:
        return []

    headers = [str(h or "").strip() for h in rows[0]]
    dep_indices = [i for i, h in enumerate(headers) if "departure" in h.lower()]
    arr_indices = [i for i, h in enumerate(headers) if "arrival" in h.lower()]

    if len(dep_indices) < 1 or len(arr_indices) < 1:
        return []

    results = []

    # Parse each direction (up to 2)
    for direction_idx in range(min(len(dep_indices), 2)):
        dep_col = dep_indices[direction_idx]
        # Pair the dep with the nearest arr_col after it
        arr_col_candidates = [a for a in arr_indices if a > dep_col]
        if not arr_col_candidates:
            continue
        arr_col = arr_col_candidates[0]

        from_city = _extract_city(headers[dep_col])
        to_city = _extract_city(headers[arr_col])

        # via_stops between dep_col and arr_col
        stop_keywords = {"departure", "arrival", "bus no", "no", "return"}
        via_cols = [
            headers[i]
            for i in range(dep_col + 1, arr_col)
            if not any(kw in headers[i].lower() for kw in stop_keywords)
            and headers[i]
        ]

        for row in rows[1:]:
            if len(row) <= arr_col:
                continue
            dep = _fmt_time(row[dep_col])
            if not dep:
                continue
            arr = _fmt_time(row[arr_col])

            results.append({
                "from_city": from_city,
                "to_city": to_city,
                "departure_time": dep,
                "arrival_time": arr,
                "service_class": default_class,
                "operator": None,
                "via_stops": json.dumps(via_cols) if via_cols else None,
                "route_no": route_info.get("route_no"),
                "route_name": route_info.get("route_name"),
                "duration_hours": route_info.get("duration_hours"),
                "day_type": "all",
            })

    return results


def _fill_cities_from_sheet_name(records: list[dict], sheet_name: str) -> None:
    """Fill missing from_city / to_city using sheet name."""
    fc, tc = _parse_direction(sheet_name)
    for r in records:
        if not r["from_city"]:
            r["from_city"] = fc
        if not r["to_city"]:
            r["to_city"] = tc


def process_file(path: Path) -> list[dict]:
    try:
        wb = openpyxl.load_workbook(path, data_only=True)
    except Exception as e:
        print(f"  [SKIP] Cannot open {path.name}: {e}")
        return []

    default_class = _folder_class(path)
    route_info = _get_route_info(wb)

    # Infer route_name from filename if not found in sheets
    if "route_name" not in route_info:
        stem = path.stem.replace("_Translated", "").replace("_Timetable", "")
        route_info["route_name"] = stem.replace("_", " ").strip()

    records: list[dict] = []

    for sheet_name in wb.sheetnames:
        if _skip_sheet(sheet_name):
            continue

        ws = wb[sheet_name]
        if ws.max_row < 2:
            continue

        headers = [str(c.value or "").strip() for c in ws[1]]
        if not any(headers):
            continue

        # Detect old merged-header format (title text in first cell)
        if any(
            kw in headers[0].lower()
            for kw in ("timetable", "route 0", "route 1", "route 2", "route 4",
                       "route 5", "route 6", "route 7", "route 8", "route 9")
        ):
            print(f"  [SKIP sheet] old format: {path.name} / {sheet_name}")
            continue

        dep_count = sum(1 for h in headers if "departure" in h.lower())

        if dep_count >= 2:
            # Expressway-style: both directions in one sheet
            recs = _parse_expressway_sheet(ws, default_class, route_info)
        else:
            recs = _parse_dual_sheet(ws, default_class, route_info)

        _fill_cities_from_sheet_name(recs, sheet_name)
        records.extend(recs)

    # Filter out rows with no from/to city or no departure
    records = [
        r for r in records
        if r.get("from_city") and r.get("to_city") and r.get("departure_time")
    ]
    return records


def main():
    all_records: list[dict] = []

    for xlsx_path in sorted(DATA_DIR.rglob("*.xlsx")):
        if xlsx_path.name in SKIP_FILES:
            print(f"[SKIP] {xlsx_path.name}")
            continue
        print(f"[LOAD] {xlsx_path.relative_to(ROOT)}")
        recs = process_file(xlsx_path)
        print(f"       -> {len(recs)} schedules")
        all_records.extend(recs)

    OUT_FILE.parent.mkdir(parents=True, exist_ok=True)
    with open(OUT_FILE, "w", encoding="utf-8") as f:
        json.dump(all_records, f, ensure_ascii=False, indent=2)

    print(f"\nDone. {len(all_records)} total schedules → {OUT_FILE}")


if __name__ == "__main__":
    main()
