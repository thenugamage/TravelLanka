from __future__ import annotations

from typing import Any, Dict, List, Optional

from pydantic import BaseModel, Field


class DayOutProfile(BaseModel):
    has_destination: Optional[bool] = None
    destination: Optional[str] = None
    interests: List[str] = Field(default_factory=list)
    start_location: Optional[str] = None
    group_size: Optional[int] = None
    has_kids: Optional[bool] = None
    duration: Optional[str] = None          # "half_day" | "full_day"
    budget_per_person_lkr: Optional[float] = None
    transport_preference: Optional[str] = None


class DayOutTimeSlot(BaseModel):
    time: str
    activity: str
    location: Optional[str] = None
    duration: str
    cost_lkr: Optional[float] = None
    notes: Optional[str] = None


class DayOutPlan(BaseModel):
    destination: str
    destination_lat: Optional[float] = None
    destination_lng: Optional[float] = None
    tagline: str
    travel_info: str
    travel_duration_str: str
    travel_cost_per_person_lkr: float
    schedule: List[DayOutTimeSlot]
    food_spots: List[str]
    highlights: List[str]
    tips: List[str]
    entry_fees_per_person_lkr: float
    food_budget_per_person_lkr: float
    total_per_person_lkr: float
    best_for: str
    weather_note: Optional[str] = None
    weather_warning: Optional[str] = None


class DayOutChatMessage(BaseModel):
    role: str
    content: str


class DayOutChatRequest(BaseModel):
    message: str
    history: List[DayOutChatMessage] = Field(default_factory=list)
    current_plan: Optional[Dict[str, Any]] = None
    profile: Optional[DayOutProfile] = None


class DayOutChatResponse(BaseModel):
    reply: str
    plan: Optional[DayOutPlan] = None
    profile: Optional[DayOutProfile] = None
    is_complete: bool = False
