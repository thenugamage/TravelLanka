"""
seed_extra_transport.py
────────────────────────
Adds realistic transport connections (bus, train) linking new and existing
destinations in the TravelLanka database.

Run inside Docker:
    docker exec travellanka_api python scripts/seed_extra_transport.py
"""

import os
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from app.models.destination import Destination
from app.models.transport_edge import TransportEdge
import logging

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
log = logging.getLogger(__name__)

DATABASE_URL = os.getenv(
    "DATABASE_URL",
    "postgresql+psycopg://travellanka:travellanka@db:5432/travellanka",
)

NEW_TRANSPORT_EDGES = [
    # East Coast Links
    {"from": "Trincomalee", "to": "Nilaveli", "transport_type": "bus", "duration_hours": 0.5, "cost_lkr": 100},
    {"from": "Batticaloa", "to": "Pasikudah", "transport_type": "bus", "duration_hours": 1.0, "cost_lkr": 150},
    {"from": "Colombo", "to": "Trincomalee", "transport_type": "bus", "duration_hours": 6.5, "cost_lkr": 1200},
    {"from": "Colombo", "to": "Trincomalee", "transport_type": "train", "duration_hours": 8.0, "cost_lkr": 1500},
    {"from": "Arugam Bay", "to": "Batticaloa", "transport_type": "bus", "duration_hours": 3.5, "cost_lkr": 600},

    # South Coast / Deep South Links
    {"from": "Galle", "to": "Unawatuna", "transport_type": "bus", "duration_hours": 0.2, "cost_lkr": 50},
    {"from": "Unawatuna", "to": "Weligama", "transport_type": "bus", "duration_hours": 0.5, "cost_lkr": 100},
    {"from": "Weligama", "to": "Mirissa", "transport_type": "bus", "duration_hours": 0.2, "cost_lkr": 50},
    {"from": "Mirissa", "to": "Matara", "transport_type": "bus", "duration_hours": 0.5, "cost_lkr": 100},
    {"from": "Matara", "to": "Dikwella", "transport_type": "bus", "duration_hours": 0.8, "cost_lkr": 150},
    {"from": "Dikwella", "to": "Hiriketiya", "transport_type": "bus", "duration_hours": 0.1, "cost_lkr": 50},
    {"from": "Matara", "to": "Tangalle", "transport_type": "bus", "duration_hours": 1.2, "cost_lkr": 200},
    {"from": "Tangalle", "to": "Hambantota", "transport_type": "bus", "duration_hours": 1.0, "cost_lkr": 150},
    
    # Central / Hill Country Links
    {"from": "Kandy", "to": "Pinnawala", "transport_type": "bus", "duration_hours": 1.5, "cost_lkr": 300},
    {"from": "Nuwara Eliya", "to": "Haputale", "transport_type": "train", "duration_hours": 2.5, "cost_lkr": 400},
    {"from": "Haputale", "to": "Ella", "transport_type": "train", "duration_hours": 1.5, "cost_lkr": 200},
    {"from": "Ella", "to": "Badulla", "transport_type": "train", "duration_hours": 1.0, "cost_lkr": 150},
    {"from": "Badulla", "to": "Bandarawela", "transport_type": "train", "duration_hours": 0.8, "cost_lkr": 100},
    
    # Cultural Triangle & North
    {"from": "Anuradhapura", "to": "Jaffna", "transport_type": "train", "duration_hours": 4.5, "cost_lkr": 1000},
    {"from": "Anuradhapura", "to": "Jaffna", "transport_type": "bus", "duration_hours": 5.0, "cost_lkr": 900},
    {"from": "Dambulla", "to": "Habarana", "transport_type": "bus", "duration_hours": 0.5, "cost_lkr": 100},
    {"from": "Habarana", "to": "Polonnaruwa", "transport_type": "bus", "duration_hours": 1.5, "cost_lkr": 250},
    {"from": "Colombo", "to": "Jaffna", "transport_type": "train", "duration_hours": 7.5, "cost_lkr": 2000},
    {"from": "Colombo", "to": "Jaffna", "transport_type": "bus", "duration_hours": 8.5, "cost_lkr": 1800},
    
    # West Coast & Safari
    {"from": "Colombo", "to": "Mount Lavinia", "transport_type": "train", "duration_hours": 0.3, "cost_lkr": 50},
    {"from": "Colombo", "to": "Bentota", "transport_type": "train", "duration_hours": 1.8, "cost_lkr": 300},
    {"from": "Bentota", "to": "Beruwala", "transport_type": "bus", "duration_hours": 0.2, "cost_lkr": 50},
    {"from": "Colombo", "to": "Udawalawe", "transport_type": "bus", "duration_hours": 4.5, "cost_lkr": 1000},
    {"from": "Anuradhapura", "to": "Wilpattu", "transport_type": "bus", "duration_hours": 1.5, "cost_lkr": 300},
]

def main():
    engine = create_engine(DATABASE_URL)
    SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
    db = SessionLocal()

    try:
        rows = db.query(Destination).all()
        name_to_id = {r.name.lower(): r.id for r in rows}
        
        inserted = 0
        for t in NEW_TRANSPORT_EDGES:
            from_id = name_to_id.get(t["from"].lower())
            to_id = name_to_id.get(t["to"].lower())
            
            if not from_id or not to_id:
                # One of the destinations isn't in DB yet (or misspelled)
                continue
            
            exists = db.query(TransportEdge).filter(
                TransportEdge.from_destination_id == from_id,
                TransportEdge.to_destination_id == to_id,
                TransportEdge.transport_type == t["transport_type"],
            ).first()

            if not exists:
                db.add(TransportEdge(
                    from_destination_id=from_id,
                    to_destination_id=to_id,
                    transport_type=t["transport_type"],
                    duration_hours=t["duration_hours"],
                    cost_lkr=t["cost_lkr"],
                ))
                inserted += 1

        db.commit()
        log.info(f"✅ Successfully checked and inserted {inserted} new transport edges!")

    except Exception as e:
        log.error(f"Error seeding extended transport edges: {e}")
        db.rollback()
    finally:
        db.close()

if __name__ == "__main__":
    main()
