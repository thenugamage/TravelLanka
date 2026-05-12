"""
POI (Point of Interest) router.

Endpoints:
  GET /poi/nearby          — places within a radius, optional category filter
  GET /poi/search          — text search across name/address
  GET /poi/categories      — category/subcategory summary with counts
  GET /poi/{id}            — single place detail
"""
from __future__ import annotations

import logging

from fastapi import APIRouter, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.schemas.place import CategoryListResponse, CategorySummary, NearbyPOIResponse, PlaceOut
from app.services.poi_service import get_category_summary, get_nearby_places, search_places

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/poi", tags=["Points of Interest"])

# Valid top-level categories
_VALID_CATEGORIES = {
    "accommodation", "food", "emergency", "banking",
    "transport", "shopping", "parks", "attraction",
}


@router.get("/nearby", response_model=NearbyPOIResponse)
def nearby_poi(
    lat: float = Query(..., description="User latitude"),
    lng: float = Query(..., description="User longitude"),
    radius: float = Query(3.0, ge=0.1, le=50.0, description="Search radius in km"),
    category: str | None = Query(None, description="Filter by top-level category"),
    subcategory: str | None = Query(None, description="Filter by subcategory"),
    min_rating: float = Query(0.0, ge=0.0, le=5.0),
    limit: int = Query(50, ge=1, le=200),
    db: Session = Depends(get_db),
):
    """
    Return POIs stored in the database within `radius` km of the given
    coordinates.  Results are sorted nearest-first.

    Typical category values:
      accommodation | food | emergency | banking | transport |
      shopping | parks | attraction
    """
    if category and category not in _VALID_CATEGORIES:
        raise HTTPException(
            status_code=400,
            detail=f"Invalid category '{category}'. Valid: {sorted(_VALID_CATEGORIES)}",
        )

    places = get_nearby_places(
        db,
        lat=lat,
        lng=lng,
        radius_km=radius,
        category=category,
        subcategory=subcategory,
        min_rating=min_rating,
        limit=limit,
    )

    return NearbyPOIResponse(
        total=len(places),
        places=[PlaceOut.model_validate(p) for p in places],
    )


@router.get("/search", response_model=NearbyPOIResponse)
def search_poi(
    q: str = Query(..., min_length=2, description="Name or address keyword"),
    lat: float | None = Query(None, description="Optional centre latitude for geo-ranking"),
    lng: float | None = Query(None, description="Optional centre longitude for geo-ranking"),
    radius: float = Query(50.0, ge=0.1, le=300.0, description="Geo-filter radius in km (only when lat/lng supplied)"),
    category: str | None = Query(None),
    limit: int = Query(30, ge=1, le=100),
    db: Session = Depends(get_db),
):
    """
    Full-text search on place name and address.
    When lat/lng is provided, results are sorted by distance from that point.
    """
    if category and category not in _VALID_CATEGORIES:
        raise HTTPException(
            status_code=400,
            detail=f"Invalid category '{category}'. Valid: {sorted(_VALID_CATEGORIES)}",
        )

    places = search_places(
        db,
        query_str=q,
        lat=lat,
        lng=lng,
        radius_km=radius,
        category=category,
        limit=limit,
    )

    return NearbyPOIResponse(
        total=len(places),
        places=[PlaceOut.model_validate(p) for p in places],
    )


@router.get("/categories", response_model=CategoryListResponse)
def list_categories(db: Session = Depends(get_db)):
    """
    Return all categories and subcategories in the database with place counts.
    Useful for populating filter menus on the frontend.
    """
    data = get_category_summary(db)
    cat_list = [
        CategorySummary(
            category=cat,
            subcategories=info["subcategories"],
            count=info["count"],
        )
        for cat, info in data["categories"].items()
    ]
    cat_list.sort(key=lambda c: c.count, reverse=True)
    return CategoryListResponse(
        categories=cat_list,
        total_places=data["total_places"],
    )


@router.get("/{place_id}", response_model=PlaceOut)
def get_place(place_id: int, db: Session = Depends(get_db)):
    """Return a single POI by its database ID."""
    from app.models.place import Place
    p = db.query(Place).filter(Place.id == place_id).first()
    if not p:
        raise HTTPException(status_code=404, detail="Place not found")
    return PlaceOut.model_validate(p)
