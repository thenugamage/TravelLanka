from pydantic import BaseModel
from typing import Optional


class DestinationOut(BaseModel):
    id: int
    name: str
    region: str
    lat: float
    lng: float
    tags: str

    # Google Places enrichment (nullable until population script runs)
    google_place_id: Optional[str] = None
    description: Optional[str] = None
    rating: Optional[float] = None
    user_ratings_total: Optional[int] = None
    photo_url: Optional[str] = None
    formatted_address: Optional[str] = None

    class Config:
        from_attributes = True


class HotelOut(BaseModel):
    id: int
    destination_id: int
    name: str
    address: Optional[str] = None
    rating: Optional[float] = None
    user_ratings_total: Optional[int] = None
    price_level: Optional[int] = None
    price_per_night_lkr: Optional[float] = None
    photo_url: Optional[str] = None
    business_status: Optional[str] = None
    website: Optional[str] = None
    phone: Optional[str] = None
    lat: Optional[float] = None
    lng: Optional[float] = None

    class Config:
        from_attributes = True


class AttractionOut(BaseModel):
    id: int
    destination_id: int
    name: str
    category: Optional[str] = None
    description: Optional[str] = None
    lat: Optional[float] = None
    lng: Optional[float] = None
    address: Optional[str] = None
    rating: Optional[float] = None
    user_ratings_total: Optional[int] = None
    avg_visit_minutes: Optional[int] = None
    entry_fee_lkr: Optional[float] = None
    photo_url: Optional[str] = None
    open_now: Optional[bool] = None
    business_status: Optional[str] = None
    popularity: Optional[float] = None
    website: Optional[str] = None

    class Config:
        from_attributes = True