from __future__ import annotations
from typing import Set, TYPE_CHECKING

if TYPE_CHECKING:
    from sqlalchemy.orm import Session

# Names of all destinations included in the MVP planner.
# IDs are resolved at runtime via get_mvp_ids(db) to stay DB-agnostic.
MVP_DESTINATION_NAMES: Set[str] = {
    # Western Province
    "Colombo", "Kalutara", "Negombo", "Mount Lavinia", "Beruwala",
    # Southern Province
    "Galle", "Mirissa", "Yala", "Hambantota", "Hikkaduwa",
    "Unawatuna", "Matara", "Tangalle", "Weligama", "Kataragama",
    "Dikwella", "Hiriketiya", "Udawalawe",
    # Central Province
    "Kandy", "Nuwara Eliya", "Sigiriya", "Dambulla", "Habarana",
    "Pinnawala", "Kitulgala", "Adams Peak", "Matale",
    # Uva Province
    "Ella", "Haputale", "Badulla", "Bandarawela",
    # North Central Province
    "Anuradhapura", "Polonnaruwa",
    # Eastern Province
    "Arugam Bay", "Trincomalee", "Pasikudah", "Batticaloa", "Nilaveli",
    # Northern Province
    "Jaffna",
    # Sabaragamuwa Province
    "Sinharaja",
}


def get_mvp_ids(db: "Session") -> Set[int]:
    """Return the set of destination IDs whose names are in MVP_DESTINATION_NAMES."""
    from app.models.destination import Destination
    rows = db.query(Destination).filter(
        Destination.name.in_(MVP_DESTINATION_NAMES)
    ).all()
    return {r.id for r in rows}
