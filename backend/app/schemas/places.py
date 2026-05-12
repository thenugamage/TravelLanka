from __future__ import annotations

from typing import List, Optional

from pydantic import BaseModel, Field


# ── Nearby Places ──────────────────────────────────────────────────────────────

class NearbyPlaceOut(BaseModel):
    place_id: str
    name: str
    lat: float
    lng: float
    rating: Optional[float] = None
    user_ratings_total: Optional[int] = None
    price_level: Optional[int] = None
    open_now: Optional[bool] = None
    types: List[str] = Field(default_factory=list)
    vicinity: Optional[str] = None
    photo_url: Optional[str] = None
    business_status: Optional[str] = None


class NearbyPlacesResponse(BaseModel):
    restaurants: List[NearbyPlaceOut] = Field(default_factory=list)
    attractions: List[NearbyPlaceOut] = Field(default_factory=list)
    shopping: List[NearbyPlaceOut] = Field(default_factory=list)
    parks: List[NearbyPlaceOut] = Field(default_factory=list)
    hospitals: List[NearbyPlaceOut] = Field(default_factory=list)
    police: List[NearbyPlaceOut] = Field(default_factory=list)
    pharmacies: List[NearbyPlaceOut] = Field(default_factory=list)


# ── Place Details ──────────────────────────────────────────────────────────────

class PlaceReview(BaseModel):
    author_name: Optional[str] = None
    rating: Optional[float] = None
    text: Optional[str] = None
    relative_time: Optional[str] = None


class PlaceDetailsResponse(BaseModel):
    place_id: str
    name: Optional[str] = None
    rating: Optional[float] = None
    user_ratings_total: Optional[int] = None
    formatted_address: Optional[str] = None
    phone_number: Optional[str] = None
    website: Optional[str] = None
    opening_hours: Optional[List[str]] = None
    open_now: Optional[bool] = None
    reviews: List[PlaceReview] = Field(default_factory=list)
    photo_urls: List[str] = Field(default_factory=list)
    google_maps_url: Optional[str] = None
    price_level: Optional[int] = None
    types: List[str] = Field(default_factory=list)
    business_status: Optional[str] = None


# ── Distance Matrix ────────────────────────────────────────────────────────────

class DistanceResponse(BaseModel):
    origin: str
    destination: str
    distance_km: Optional[float] = None
    duration_minutes: Optional[float] = None
    distance_text: Optional[str] = None
    duration_text: Optional[str] = None
    mode: str = "driving"


# ── Weather ────────────────────────────────────────────────────────────────────

class WeatherResponse(BaseModel):
    available: bool = True
    temperature: Optional[float] = None
    feels_like: Optional[float] = None
    humidity: Optional[int] = None
    condition: Optional[str] = None
    description: Optional[str] = None
    icon: Optional[str] = None
    wind_speed: Optional[float] = None
    city: Optional[str] = None
    is_outdoor_friendly: bool = True


# ── Smart Planner ──────────────────────────────────────────────────────────────

class SmartPlannerRequest(BaseModel):
    lat: float
    lng: float
    max_travel_hours: float = Field(default=3.0, ge=0.5, le=12.0)


class SmartPlaceSummary(BaseModel):
    place_id: str
    name: str
    lat: float
    lng: float
    category: str
    rating: Optional[float] = None
    price_level: Optional[int] = None
    open_now: Optional[bool] = None
    photo_url: Optional[str] = None
    vicinity: Optional[str] = None
    types: List[str] = Field(default_factory=list)


class SmartPlannerResponse(BaseModel):
    weather: Optional[WeatherResponse] = None
    weather_explanation: str
    places_to_visit: List[SmartPlaceSummary] = Field(default_factory=list)
    recommended_restaurants: List[SmartPlaceSummary] = Field(default_factory=list)
    travel_time_minutes: Optional[float] = None
    total_places: int


# ── Multi-Location Trip Distance ───────────────────────────────────────────────

class TripLocation(BaseModel):
    lat: float
    lng: float
    name: Optional[str] = None


class TripLeg(BaseModel):
    from_name: Optional[str] = None
    to_name: Optional[str] = None
    distance_km: Optional[float] = None
    duration_minutes: Optional[float] = None
    distance_text: Optional[str] = None
    duration_text: Optional[str] = None


class TripDistanceRequest(BaseModel):
    locations: List[TripLocation] = Field(..., min_length=2)


class TripDistanceResponse(BaseModel):
    total_distance_km: float
    total_duration_minutes: float
    legs: List[TripLeg] = Field(default_factory=list)
    route_polyline: Optional[str] = None  # encoded polyline for the full route


# ── Directions API ─────────────────────────────────────────────────────────────

class TransitStep(BaseModel):
    """One TRANSIT step within a route (bus stop, train segment, etc.)."""
    instruction: Optional[str] = None
    distance_text: Optional[str] = None
    duration_text: Optional[str] = None
    vehicle_type: Optional[str] = None   # BUS, SUBWAY, RAIL, TRAM, …
    line_name: Optional[str] = None      # short name or full name of the line
    departure_stop: Optional[str] = None
    arrival_stop: Optional[str] = None
    num_stops: Optional[int] = None


class DirectionsResponse(BaseModel):
    origin: str
    destination: str
    distance_km: float
    duration_minutes: float
    distance_text: str
    duration_text: str
    mode: str
    polyline: str                                          # encoded overview polyline
    transit_steps: List[TransitStep] = Field(default_factory=list)
