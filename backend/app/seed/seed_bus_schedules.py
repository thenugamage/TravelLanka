"""Seed bus_schedules table from backend/data/bus_schedules.json."""
import json
from pathlib import Path

from sqlalchemy.orm import Session

from app.models.bus_schedule import BusSchedule

_DATA_FILE = Path(__file__).resolve().parents[2] / "data" / "bus_schedules.json"


def seed_bus_schedules(db: Session) -> None:
    if db.query(BusSchedule).first():
        return  # already seeded

    if not _DATA_FILE.exists():
        return

    records = json.loads(_DATA_FILE.read_text(encoding="utf-8"))
    db.bulk_insert_mappings(BusSchedule, records)
    db.commit()
