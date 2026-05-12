from pydantic import BaseModel
from typing import List, Literal, Optional

TransportType = Literal["bus", "train", "tuk"]


class TransportEdgeOut(BaseModel):
    id: int
    from_destination_id: int
    to_destination_id: int
    from_name: str
    to_name: str
    transport_type: TransportType
    duration_hours: float
    cost_lkr: float


# ── Transport comparison schemas ───────────────────────────────────────────────

class TransportOption(BaseModel):
    """One mode's price/duration for a specific route."""
    transport_type: str
    display_name: str
    duration_hours: float
    cost_lkr: float
    is_db_route: bool   # True = verified DB edge; False = estimated from formula


class TransportComparisonOut(BaseModel):
    """All available transport modes for a route, sorted by cost."""
    from_name: str
    to_name: str
    distance_km: float                    # straight-line (haversine) km
    road_distance_km: Optional[float] = None  # actual road km from Directions API
    options: List[TransportOption]