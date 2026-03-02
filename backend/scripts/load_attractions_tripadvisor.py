import os
import re
from typing import Dict, Any, List, Optional

import pandas as pd
from sqlalchemy import create_engine, MetaData, Table, select, func
from sqlalchemy.dialects.postgresql import insert as pg_insert


CSV_PATH = os.getenv(
    "ATTRACTIONS_CSV",
    "/app/data/raw/attractions_tripadvisor/colombo_tripadvisor_locations.csv",
)

DATABASE_URL = os.getenv("DATABASE_URL")

# Colombo dataset -> default destination
DEFAULT_DESTINATION_NAME = os.getenv("DEFAULT_DESTINATION_NAME", "Colombo")

# Keep only attractions for MVP (skip hotels/restaurants)
ATTRACTIONS_ONLY = os.getenv("ATTRACTIONS_ONLY", "1") == "1"


def norm(s: str) -> str:
    s = (s or "").strip().lower()
    s = re.sub(r"\s+", "_", s)
    s = re.sub(r"[^a-z0-9_]", "", s)
    return s


def pick(row: Dict[str, Any], candidates: List[str]) -> Optional[Any]:
    for c in candidates:
        if c in row:
            v = row.get(c)
            if pd.notna(v) and str(v).strip() != "":
                return v
    return None


def to_float(v) -> Optional[float]:
    try:
        if v is None or (isinstance(v, float) and pd.isna(v)):
            return None
        return float(str(v).strip())
    except Exception:
        return None


def get_destination_id(conn, destinations: Table, name: str) -> int:
    """
    Finds destination id by name (case-insensitive).
    IMPORTANT: We DO NOT auto-insert destinations here because your table has NOT NULL fields like region.
    """
    if "name" not in destinations.c or "id" not in destinations.c:
        raise RuntimeError("destinations table must have id and name columns.")

    q = select(destinations.c.id).where(func.lower(destinations.c.name) == name.lower()).limit(1)
    row = conn.execute(q).fetchone()
    if not row:
        raise RuntimeError(
            f"Destination '{name}' not found in destinations table. "
            f"Add it via your proper seeding (with region etc.), then re-run."
        )
    return int(row[0])


def main():
    if not DATABASE_URL:
        raise RuntimeError("DATABASE_URL env var not set")
    if not os.path.exists(CSV_PATH):
        raise FileNotFoundError(f"CSV not found: {CSV_PATH}")

    df = pd.read_csv(CSV_PATH)
    df.columns = [norm(c) for c in df.columns]

    engine = create_engine(DATABASE_URL)
    md = MetaData()
    attractions = Table("attractions", md, autoload_with=engine)
    destinations = Table("destinations", md, autoload_with=engine)

    a_cols = {c.name for c in attractions.columns}

    # destination_id is NOT NULL in your DB -> must be provided
    if "destination_id" not in a_cols:
        raise RuntimeError("attractions table must have destination_id column (NOT NULL in your DB).")

    # MVP upsert key: name (you already added UNIQUE(name))
    if "name" not in a_cols:
        raise RuntimeError("attractions table must have name column.")

    rows: List[Dict[str, Any]] = []

    with engine.begin() as conn:
        colombo_id = get_destination_id(conn, destinations, DEFAULT_DESTINATION_NAME)
        print(f"Using destination '{DEFAULT_DESTINATION_NAME}' id={colombo_id}")

        for _, r in df.iterrows():
            row = r.to_dict()

            name = str(pick(row, ["name", "title", "attraction", "location_name"]) or "").strip()
            if not name:
                continue

            category = pick(row, ["category", "type", "subtype", "attraction_type"])
            category_norm = str(category).strip().lower() if category is not None else ""

            if ATTRACTIONS_ONLY and category_norm and category_norm != "attraction":
                continue

            rating = to_float(pick(row, ["rating", "overall_rating", "bubble_rating"]))
            lat = to_float(pick(row, ["lat", "latitude"]))
            lng = to_float(pick(row, ["lng", "lon", "longitude"]))

            payload: Dict[str, Any] = {
                "name": name,
                "destination_id": colombo_id,  # ✅ REQUIRED
            }

            if "category" in a_cols and category_norm:
                payload["category"] = category_norm
            if "rating" in a_cols and rating is not None:
                payload["rating"] = rating
            if "lat" in a_cols and lat is not None:
                payload["lat"] = lat
            if "lng" in a_cols and lng is not None:
                payload["lng"] = lng

            rows.append(payload)

        if not rows:
            print("No rows to import (after filtering).")
            return

        stmt = pg_insert(attractions).values(rows)

        # ✅ update ONLY columns we inserted; never touch id/destination_id on update
        insert_cols = set(rows[0].keys())
        conflict_cols = {"name"}

        update_cols = {
            col: stmt.excluded[col]
            for col in insert_cols
            if col not in conflict_cols and col != "destination_id"
        }

        stmt = stmt.on_conflict_do_update(
            index_elements=["name"],
            set_=update_cols,
        )

        result = conn.execute(stmt)
        print(f"Upserted rows: {result.rowcount}")

        sample = conn.execute(
            select(attractions.c.id, attractions.c.destination_id, attractions.c.name).order_by(attractions.c.id).limit(5)
        ).fetchall()
        print("Sample:", sample)


if __name__ == "__main__":
    main()