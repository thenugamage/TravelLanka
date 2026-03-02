from pydantic import BaseModel, Field
from typing import List, Optional, Literal

TransportType = Literal["bus", "train", "tuk"]


class GenerateItineraryRequest(BaseModel):
    days: int = Field(..., ge=1, le=14)
    budget_lkr: float = Field(..., gt=0)
    group_size: int = Field(1, ge=1, le=20)
    interests: List[str] = Field(default_factory=list)
    start_location: str = Field(default="Colombo")


class ItineraryLeg(BaseModel):
    from_place: str
    to_place: str
    transport_type: TransportType
    duration_hours: float
    cost_lkr: float


class ItineraryDay(BaseModel):
    day: int
    base: str
    morning: str
    afternoon: str
    evening: str
    day_cost_lkr: float


class CostBreakdown(BaseModel):
    hotel_lkr: float
    food_lkr: float
    activities_lkr: float
    transport_lkr: float
    total_lkr: float


class GenerateItineraryResponse(BaseModel):
    total_cost_lkr: float
    remaining_budget_lkr: float
    cost_breakdown: CostBreakdown
    legs: List[ItineraryLeg]
    days: List[ItineraryDay]
    notes: Optional[str] = None

class GenerateItineraryTextRequest(BaseModel):
    text: str = Field(min_length=5, max_length=2000)