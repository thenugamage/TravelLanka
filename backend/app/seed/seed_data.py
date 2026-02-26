from sqlalchemy.orm import Session
from app.models.destination import Destination
from app.models.transport_edge import TransportEdge

SEED_DESTINATIONS = [
    {"name": "Colombo", "region": "Western", "lat": 6.9271, "lng": 79.8612, "tags": "city,food"},
    {"name": "Kandy", "region": "Central", "lat": 7.2906, "lng": 80.6337, "tags": "culture,temple"},
    {"name": "Ella", "region": "Uva", "lat": 6.8721, "lng": 81.0460, "tags": "nature,hiking"},
    {"name": "Nuwara Eliya", "region": "Central", "lat": 6.9497, "lng": 80.7891, "tags": "tea,nature"},
    {"name": "Sigiriya", "region": "Central", "lat": 7.9569, "lng": 80.7603, "tags": "culture,history"},
    {"name": "Galle", "region": "Southern", "lat": 6.0535, "lng": 80.2210, "tags": "beach,history"},
    {"name": "Mirissa", "region": "Southern", "lat": 5.9483, "lng": 80.4716, "tags": "beach,whales"},
    {"name": "Yala", "region": "Southern", "lat": 6.3674, "lng": 81.5203, "tags": "wildlife,safari"},
]

# NOTE: IDs depend on insert order, so we seed transport by NAME mapping (safe)
SEED_TRANSPORT_BY_NAME = [
    {"from": "Colombo", "to": "Kandy", "transport_type": "train", "duration_hours": 4.0, "cost_lkr": 600},
    {"from": "Kandy", "to": "Ella", "transport_type": "train", "duration_hours": 6.0, "cost_lkr": 500},
    {"from": "Galle", "to": "Mirissa", "transport_type": "bus", "duration_hours": 1.0, "cost_lkr": 200},
    {"from": "Kandy", "to": "Sigiriya", "transport_type": "bus", "duration_hours": 2.5, "cost_lkr": 400},
]

def seed_destinations(db: Session):
    for d in SEED_DESTINATIONS:
        exists = db.query(Destination).filter(Destination.name == d["name"]).first()
        if not exists:
            db.add(Destination(**d))
    db.commit()

def seed_transport(db: Session):
    # build name->id map
    rows = db.query(Destination).all()
    name_to_id = {r.name: r.id for r in rows}

    for t in SEED_TRANSPORT_BY_NAME:
        from_id = name_to_id.get(t["from"])
        to_id = name_to_id.get(t["to"])
        if not from_id or not to_id:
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
    db.commit()