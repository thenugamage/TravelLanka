from pydantic import BaseModel, Field
from typing import List, Optional, Literal, Dict, Any, Union

class BudgetViolationError(Exception):
    pass

class RoutingError(Exception):
    pass

TransportType = Literal["bus", "train", "tuk", "tuk_tuk"]

class MapPoint(BaseModel):
    name: str
    lat: Optional[float] = None
    lng: Optional[float] = None

class AttractionItem(MapPoint):
    id: int
    photo_url: Optional[str] = None
    category: Optional[str] = None

class HotelItem(MapPoint):
    id: Union[int, str]   # int from DB, str from StayEasy partner API
    photo_url: Optional[str] = None
    price_per_night_lkr: float
    rating: Optional[float] = None

class GenerateItineraryRequest(BaseModel):
    days: int = Field(..., ge=1, le=14)
    budget_lkr: float = Field(..., gt=0)
    group_size: int = Field(1, ge=1, le=20)
    interests: List[str] = Field(default_factory=list)
    start_location: str = Field(default="Colombo")
    current_location: Optional[str] = None
    end_location: Optional[str] = None
    return_to_start: Optional[bool] = None
    travel_pace: Optional[str] = None
    transport_preferences: List[str] = Field(default_factory=list)
    food_preferences: List[str] = Field(default_factory=list)
    restaurants: List[str] = Field(default_factory=list)
    traveller_type: Optional[str] = None
    accommodation_type: Optional[str] = None
    special_requirements: Optional[str] = None

class RecalculateItineraryRequest(GenerateItineraryRequest):
    # Mapping constraint: day_number (int) -> Destination Name (str)
    locked_destinations: Dict[int, str] = Field(default_factory=dict)
    # Mapping constraint: day_number (int) -> existing Hotel ID (int)
    locked_hotels: Dict[int, int] = Field(default_factory=dict)

class ItineraryLeg(BaseModel):
    from_place: str
    to_place: str
    transport_type: str  # e.g., bus, train, tuk_tuk
    duration_hours: float
    cost_lkr: float

class ItineraryDay(BaseModel):
    day: int
    base: str
    base_lat: Optional[float] = None
    base_lng: Optional[float] = None
    hotel: Optional[HotelItem] = None
    morning: List[AttractionItem] = Field(default_factory=list)
    afternoon: List[AttractionItem] = Field(default_factory=list)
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
    feedback: Optional[str] = None # Friendly AI travel buddy feedback about the choices / locks

class UserProfile(BaseModel):
    start_location: Optional[str] = None
    end_location: Optional[str] = None
    days: Optional[int] = None
    budget_lkr: Optional[float] = None
    group_size: Optional[int] = None
    travel_interests: List[str] = Field(default_factory=list)
    transport_preferences: List[str] = Field(default_factory=list)
    accommodation_type: Optional[str] = None
    missing_fields: List[str] = Field(default_factory=list)

class GenerateItineraryTextRequest(BaseModel):
    text: str = Field(min_length=5, max_length=2000)