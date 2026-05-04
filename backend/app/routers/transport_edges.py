from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.models.destination import Destination
from app.models.transport_edge import TransportEdge
from app.schemas.transport_edge import TransportEdgeOut, TransportOption, TransportComparisonOut
from app.services.transport_graph import _haversine_km
from app.services.transport_pricing import (
    DISPLAY_NAME, ROAD_FACTOR,
    cost_estimate, duration_estimate,
)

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


# ---------------------------------------------------------------------------
# GET /transport-edges/compare
# ---------------------------------------------------------------------------

@router.get("/compare", response_model=TransportComparisonOut)
def compare_transport(
    from_name: str = Query(..., description="Origin destination name (e.g. Colombo)"),
    to_name: str = Query(..., description="Destination name (e.g. Kandy)"),
    db: Session = Depends(get_db),
):
    """
    Returns all available transport modes (bus, train, private car, ridehail,
    and tuk-tuk for short routes) with price and duration for the given leg.

    DB-backed edges are flagged as verified; everything else is estimated from
    the Sri Lanka rate table.
    """
    from_dest = db.query(Destination).filter(Destination.name == from_name).first()
    to_dest = db.query(Destination).filter(Destination.name == to_name).first()

    if not from_dest or not to_dest:
        raise HTTPException(
            status_code=404,
            detail=f"Destination(s) not found: '{from_name}', '{to_name}'",
        )
    if from_dest.id == to_dest.id:
        raise HTTPException(status_code=400, detail="Origin and destination must differ")

    dist_km = _haversine_km(from_dest.lat, from_dest.lng, to_dest.lat, to_dest.lng)

    # Fetch all DB edges for this from → to pair
    db_edges = (
        db.query(TransportEdge)
        .filter(
            TransportEdge.from_destination_id == from_dest.id,
            TransportEdge.to_destination_id == to_dest.id,
        )
        .all()
    )
    db_by_mode: dict[str, TransportEdge] = {e.transport_type: e for e in db_edges}

    # Modes always shown
    modes = ["bus", "train", "private", "ridehail"]

    # Tuk-tuk only practical for short hops (≤ 35 road km)
    if dist_km * ROAD_FACTOR <= 35:
        modes = ["tuk"] + modes

    options: list[TransportOption] = []
    for mode in modes:
        if mode in db_by_mode:
            e = db_by_mode[mode]
            options.append(TransportOption(
                transport_type=mode,
                display_name=DISPLAY_NAME.get(mode, mode.title()),
                duration_hours=float(e.duration_hours),
                cost_lkr=float(e.cost_lkr),
                is_db_route=True,
            ))
        else:
            options.append(TransportOption(
                transport_type=mode,
                display_name=DISPLAY_NAME.get(mode, mode.title()),
                duration_hours=duration_estimate(mode, dist_km),
                cost_lkr=cost_estimate(mode, dist_km),
                is_db_route=False,
            ))

    options.sort(key=lambda o: o.cost_lkr)

    return TransportComparisonOut(
        from_name=from_name,
        to_name=to_name,
        distance_km=round(dist_km, 1),
        options=options,
    )