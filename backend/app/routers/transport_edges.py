from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.models.destination import Destination
from app.models.transport_edge import TransportEdge
from app.schemas.transport_edge import TransportEdgeOut

router = APIRouter(prefix="/transport-edges", tags=["transport-edges"])


@router.get("", response_model=list[TransportEdgeOut])
def list_transport_edges(
    from_name: str | None = Query(default=None, description="Filter by from destination name (e.g., Colombo)"),
    to_name: str | None = Query(default=None, description="Filter by to destination name (e.g., Galle)"),
    transport_type: str | None = Query(default=None, description="Filter by transport type: bus/train/tuk"),
    db: Session = Depends(get_db),
):
    # Base query
    q = db.query(TransportEdge)

    # Join/filter by names if provided
    if from_name:
        from_d = db.query(Destination).filter(Destination.name == from_name).first()
        if not from_d:
            return []
        q = q.filter(TransportEdge.from_destination_id == from_d.id)

    if to_name:
        to_d = db.query(Destination).filter(Destination.name == to_name).first()
        if not to_d:
            return []
        q = q.filter(TransportEdge.to_destination_id == to_d.id)

    if transport_type:
        q = q.filter(TransportEdge.transport_type == transport_type)

    edges = q.order_by(TransportEdge.id.asc()).all()

    # Map ids to names
    dest_ids = set()
    for e in edges:
        dest_ids.add(e.from_destination_id)
        dest_ids.add(e.to_destination_id)

    dests = db.query(Destination).filter(Destination.id.in_(list(dest_ids))).all()
    id_to_name = {d.id: d.name for d in dests}

    return [
        TransportEdgeOut(
            id=e.id,
            from_destination_id=e.from_destination_id,
            to_destination_id=e.to_destination_id,
            from_name=id_to_name.get(e.from_destination_id, "UNKNOWN"),
            to_name=id_to_name.get(e.to_destination_id, "UNKNOWN"),
            transport_type=e.transport_type,
            duration_hours=float(e.duration_hours),
            cost_lkr=float(e.cost_lkr),
        )
        for e in edges
    ]