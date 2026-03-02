import os
from typing import Dict, Any, List, Tuple
from sqlalchemy import create_engine, MetaData, Table, text

DATABASE_URL = os.getenv("DATABASE_URL")
if not DATABASE_URL:
    raise RuntimeError("DATABASE_URL env var not set")

# ✅ MVP 18 destinations only (DO NOT touch other destinations)
DEST = {
    "Colombo": 1,
    "Kandy": 2,
    "Ella": 3,
    "Nuwara Eliya": 4,
    "Sigiriya": 5,
    "Galle": 6,
    "Mirissa": 7,
    "Yala": 8,
    "Ahungalla": 10,
    "Anuradhapura": 11,
    "Arugam Bay": 12,
    "Dabulla": 13,
    "Hambantota": 15,
    "Hikkaduwa": 16,
    "Kalutara": 17,
    "Negombo": 18,
    "Polonnaruwa": 20,
    "Trincomalee": 21,
}

# (from, to, transport_type, duration_hours, cost_lkr)
# ✅ Practical MVP estimates for feasibility constraints (can refine later)
ROUTES: List[Tuple[str, str, str, float, float]] = [
    ("Colombo", "Negombo", "bus", 1.25, 300),
    ("Colombo", "Negombo", "tuk_tuk", 1.00, 4500),

    ("Colombo", "Kalutara", "train", 1.25, 200),
    ("Colombo", "Kalutara", "bus", 1.25, 350),

    ("Colombo", "Galle", "train", 2.50, 600),
    ("Colombo", "Galle", "bus", 3.00, 700),

    ("Kalutara", "Ahungalla", "bus", 1.00, 350),
    ("Ahungalla", "Hikkaduwa", "bus", 0.85, 300),
    ("Hikkaduwa", "Galle", "bus", 0.60, 200),

    ("Galle", "Mirissa", "bus", 1.00, 350),
    ("Mirissa", "Hambantota", "bus", 2.00, 600),

    ("Hambantota", "Yala", "tuk_tuk", 1.00, 4000),
    ("Mirissa", "Yala", "bus", 3.00, 900),

    ("Colombo", "Kandy", "train", 3.00, 600),
    ("Colombo", "Kandy", "bus", 3.50, 700),

    ("Kandy", "Nuwara Eliya", "bus", 2.50, 600),
    ("Nuwara Eliya", "Ella", "train", 2.80, 650),
    ("Nuwara Eliya", "Ella", "bus", 3.50, 750),

    ("Kandy", "Dabulla", "bus", 2.00, 550),
    ("Dabulla", "Sigiriya", "tuk_tuk", 0.50, 1500),

    ("Dabulla", "Polonnaruwa", "bus", 1.50, 500),
    ("Polonnaruwa", "Sigiriya", "bus", 1.25, 450),

    ("Dabulla", "Anuradhapura", "bus", 2.00, 550),

    ("Ella", "Arugam Bay", "bus", 4.00, 900),
    ("Ella", "Arugam Bay", "tuk_tuk", 3.00, 9000),

    ("Polonnaruwa", "Trincomalee", "bus", 1.80, 550),
]


def main():
    engine = create_engine(DATABASE_URL)
    md = MetaData()
    edges = Table("transport_edges", md, autoload_with=engine)

    mvp_ids = list(DEST.values())

    with engine.begin() as conn:
        # ✅ Only wipe edges connected to MVP ids (does not touch anything else)
        conn.execute(
            text(
                "DELETE FROM transport_edges "
                "WHERE from_destination_id = ANY(:ids) OR to_destination_id = ANY(:ids)"
            ),
            {"ids": mvp_ids},
        )

        rows: List[Dict[str, Any]] = []

        def add(a: str, b: str, t: str, h: float, cost: float):
            rows.append(
                {
                    "from_destination_id": DEST[a],
                    "to_destination_id": DEST[b],
                    "transport_type": t,
                    "duration_hours": float(h),
                    "cost_lkr": float(cost),
                }
            )

        # ✅ Add both directions for connectivity
        for a, b, t, h, cost in ROUTES:
            if a in DEST and b in DEST:
                add(a, b, t, h, cost)
                add(b, a, t, h, cost)

        conn.execute(edges.insert(), rows)

        total = conn.execute(text("SELECT COUNT(*) FROM transport_edges")).scalar()
        print(f"Seeded MVP transport_edges OK. Total edges now: {total}")


if __name__ == "__main__":
    main()