"""
POI Service — query the `places` table with spatial + category filtering.

Uses a bounding-box pre-filter (pure SQL) followed by an in-Python Haversine
distance check.  No PostGIS extension required.
"""
from __future__ import annotations

import math
from typing import List, Optional

from sqlalchemy import text
from sqlalchemy.orm import Session

from app.models.place import Place

# Sri Lanka bounding box — any place outside is rejected at collection time
SL_BOUNDS = {
    "min_lat": 5.85, "max_lat": 9.90,
    "min_lng": 79.60, "max_lng": 81.95,
}

# 1 degree ≈ 111 km (both lat and lng near Sri Lanka)
_DEG_PER_KM = 1.0 / 111.0


def _haversine_km(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    R = 6371.0
    phi1, phi2 = math.radians(lat1), math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlam = math.radians(lng2 - lng1)
    a = math.sin(dphi / 2) ** 2 + math.cos(phi1) * math.cos(phi2) * math.sin(dlam / 2) ** 2
    return R * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def get_nearby_places(
    db: Session,
    lat: float,
    lng: float,
    radius_km: float = 3.0,
    category: Optional[str] = None,
    subcategory: Optional[str] = None,
    min_rating: float = 0.0,
    limit: int = 50,
    exclude_closed: bool = True,
) -> List[Place]:
    """
    Return POIs within `radius_km` of (lat, lng), sorted by distance.

    Steps:
    1. Bounding-box WHERE clause (fast index scan on lat/lng).
    2. Optional category / subcategory filter.
    3. Python-side Haversine to get true distances and sort.
    """
    delta = radius_km * _DEG_PER_KM
    min_lat = lat - delta
    max_lat = lat + delta
    min_lng = lng - delta
    max_lng = lng + delta

    query = db.query(Place).filter(
        Place.lat.between(min_lat, max_lat),
        Place.lng.between(min_lng, max_lng),
    )

    if category:
        query = query.filter(Place.category == category)
    if subcategory:
        query = query.filter(Place.subcategory == subcategory)
    if min_rating > 0:
        query = query.filter(Place.rating >= min_rating)
    if exclude_closed:
        query = query.filter(
            (Place.business_status != "CLOSED_PERMANENTLY") |
            Place.business_status.is_(None)
        )

    # Fetch a larger candidate set from the bounding box, then sort by true distance
    candidates = query.limit(limit * 4).all()

    results = [
        (p, _haversine_km(lat, lng, p.lat, p.lng))
        for p in candidates
        if p.lat is not None and p.lng is not None
    ]
    results.sort(key=lambda x: x[1])
    return [p for p, dist in results if dist <= radius_km][:limit]


def search_places(
    db: Session,
    query_str: str,
    lat: Optional[float] = None,
    lng: Optional[float] = None,
    radius_km: float = 50.0,
    category: Optional[str] = None,
    limit: int = 30,
) -> List[Place]:
    """Full-text name/address search with optional geo-filter."""
    like = f"%{query_str.lower()}%"
    q = db.query(Place).filter(
        (Place.name.ilike(like)) | (Place.address.ilike(like))
    )
    if category:
        q = q.filter(Place.category == category)
    q = q.filter(
        (Place.business_status != "CLOSED_PERMANENTLY") |
        Place.business_status.is_(None)
    )

    candidates = q.limit(limit * 4 if lat else limit).all()

    if lat is not None and lng is not None:
        candidates = [
            p for p in candidates
            if p.lat and p.lng and _haversine_km(lat, lng, p.lat, p.lng) <= radius_km
        ]
        candidates.sort(
            key=lambda p: _haversine_km(lat, lng, p.lat, p.lng)
        )

    return candidates[:limit]


def get_category_summary(db: Session) -> dict:
    """Return per-category counts and subcategory lists."""
    rows = db.execute(
        text("""
            SELECT category, subcategory, COUNT(*) AS cnt
            FROM places
            WHERE business_status != 'CLOSED_PERMANENTLY'
               OR business_status IS NULL
            GROUP BY category, subcategory
            ORDER BY category, cnt DESC
        """)
    ).fetchall()

    summary: dict = {}
    total = 0
    for cat, sub, cnt in rows:
        cat = cat or "unknown"
        summary.setdefault(cat, {"subcategories": [], "count": 0})
        if sub and sub not in summary[cat]["subcategories"]:
            summary[cat]["subcategories"].append(sub)
        summary[cat]["count"] += cnt
        total += cnt

    return {"categories": summary, "total_places": total}
