from pydantic import BaseModel
from typing import Literal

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