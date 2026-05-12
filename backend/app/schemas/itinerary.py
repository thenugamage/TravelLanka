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
    entry_fee_lkr: Optional[float] = None   # per person; None = free or unknown
    opening_hours: Optional[List[str]] = None  # weekday_text from Google Places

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
    return_to_start: Optional[bool] = True      # include return journey in plan
    already_at_start: Optional[bool] = False    # True = user is already at starting location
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

class TimeSlot(BaseModel):
    time: str           # e.g. "09:00 AM"
    activity: str       # e.g. "Visit Sigiriya Rock Fortress"
    duration: str       # e.g. "~2 hours"
    notes: Optional[str] = None  # practical tip for this slot

class ItineraryDay(BaseModel):
    day: int
    base: str
    base_lat: Optional[float] = None
    base_lng: Optional[float] = None
    photo_url: Optional[str] = None      # destination hero image (S3 or Google photo)
    hotel: Optional[HotelItem] = None
    morning: List[AttractionItem] = Field(default_factory=list)
    afternoon: List[AttractionItem] = Field(default_factory=list)
    evening: str
    day_cost_lkr: float
    guidance: Optional[str] = None       # step-by-step travel guide for the day
    food_tips: Optional[str] = None      # food & restaurant recommendations
    schedule: Optional[List[TimeSlot]] = None  # realistic hour-by-hour daily schedule

class RentalOption(BaseModel):
    vehicle_type: str       # e.g. "Car", "Van", "Scooter", "Tuk-tuk"
    price_per_day_lkr: float
    total_lkr: float        # price_per_day × days
    notes: str              # e.g. "Includes driver, fuel extra"

class CostBreakdown(BaseModel):
    hotel_lkr: float
    food_lkr: float
    activities_lkr: float
    transport_lkr: float
    return_transport_lkr: float = 0.0
    fuel_cost_lkr: float = 0.0
    rental_lkr: float = 0.0         # vehicle rental cost if user chose rental
    total_lkr: float

class GenerateItineraryResponse(BaseModel):
    total_cost_lkr: float
    remaining_budget_lkr: float
    cost_breakdown: CostBreakdown
    legs: List[ItineraryLeg]
    return_leg: Optional[ItineraryLeg] = None
    rental_options: List[RentalOption] = Field(default_factory=list)  # available rental vehicles
    days: List[ItineraryDay]
    notes: Optional[str] = None
    feedback: Optional[str] = None

class UserProfile(BaseModel):
    start_location: Optional[str] = None
    end_location: Optional[str] = None
    days: Optional[int] = None
    budget_lkr: Optional[float] = None
    group_size: Optional[int] = None
    travel_interests: List[str] = Field(default_factory=list)
    transport_preferences: List[str] = Field(default_factory=list)
    accommodation_type: Optional[str] = None
    food_preferences: List[str] = Field(default_factory=list)
    already_at_start: Optional[bool] = None     # True = user is already at starting location, skip Day 1 hotel
    missing_fields: List[str] = Field(default_factory=list)

class GenerateItineraryTextRequest(BaseModel):
    text: str = Field(min_length=5, max_length=2000)