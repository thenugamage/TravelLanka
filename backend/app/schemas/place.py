from __future__ import annotations

from typing import List, Optional

from pydantic import BaseModel


class PlaceOut(BaseModel):
    id: int
    google_place_id: Optional[str] = None
    name: str
    category: Optional[str] = None
    subcategory: Optional[str] = None
    lat: Optional[float] = None
    lng: Optional[float] = None
    address: Optional[str] = None
    destination_name: Optional[str] = None
    rating: Optional[float] = None
    user_ratings_total: Optional[int] = None
    price_level: Optional[int] = None
    photo_url: Optional[str] = None
    phone: Optional[str] = None
    website: Optional[str] = None
    business_status: Optional[str] = None
    open_now: Optional[bool] = None

    model_config = {"from_attributes": True}


class NearbyPOIResponse(BaseModel):
    total: int
    places: List[PlaceOut]


class CategorySummary(BaseModel):
    category: str
    subcategories: List[str]
    count: int


class CategoryListResponse(BaseModel):
    categories: List[CategorySummary]
    total_places: int
