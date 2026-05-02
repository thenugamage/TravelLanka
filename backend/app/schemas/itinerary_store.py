from pydantic import BaseModel
from typing import List, Optional, Literal
from datetime import datetime

TransportType = Literal["bus", "train", "tuk"]


class SavedItinerarySummary(BaseModel):
    id: int
    created_at: datetime
    days: int
    start_location: str
    total_cost_lkr: float
    remaining_budget_lkr: float


class SaveCurrentItineraryRequest(BaseModel):
    days: int
    budget_lkr: float
    group_size: int
    interests: List[str]
    start_location: str
    total_cost_lkr: float
    remaining_budget_lkr: float
    cost_breakdown: dict
    legs: list
    days_plan: list
    feedback: Optional[str] = None


class SavedItineraryDetail(BaseModel):
    id: int
    created_at: datetime

    days: int
    budget_lkr: float
    group_size: int
    interests: List[str]
    start_location: str

    total_cost_lkr: float
    remaining_budget_lkr: float
    cost_breakdown: dict
    legs: list
    days_plan: list
    notes: Optional[str] = None