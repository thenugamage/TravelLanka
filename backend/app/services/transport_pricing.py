"""Shared transport pricing constants for Sri Lanka.

Used by: itinerary_service.py (cost estimation) and
         transport_edges router (comparison endpoint).

If rates change here, keep itinerary_service._TRANSPORT_RATE in sync.
"""
from __future__ import annotations

from typing import Dict

# LKR per km (road distance)
RATE: Dict[str, float] = {
    "bus":              12.0,
    "train":             8.0,
    "tuk":              65.0,
    "tuk_tuk":          65.0,
    "ridehail":         55.0,
    "private":          45.0,
    "private transfer": 40.0,
}

# Minimum charge regardless of distance
MINIMUM: Dict[str, float] = {
    "bus":              150.0,
    "train":            100.0,
    "tuk":              200.0,
    "tuk_tuk":          200.0,
    "ridehail":         350.0,
    "private":          600.0,
    "private transfer": 800.0,
}

# Average road speed (km/h) for duration estimation
SPEED_KMH: Dict[str, float] = {
    "bus":              45.0,
    "train":            35.0,
    "tuk":              30.0,
    "tuk_tuk":          30.0,
    "ridehail":         50.0,
    "private":          55.0,
    "private transfer": 50.0,
}

# Boarding / waiting buffer added to travel time (hours)
BUFFER_H: Dict[str, float] = {
    "bus":              0.50,
    "train":            0.50,
    "tuk":              0.25,
    "tuk_tuk":          0.25,
    "ridehail":         0.25,
    "private":          0.00,
    "private transfer": 0.25,
}

DISPLAY_NAME: Dict[str, str] = {
    "bus":              "Bus",
    "train":            "Train",
    "tuk":              "Tuk-tuk",
    "tuk_tuk":          "Tuk-tuk",
    "ridehail":         "Ridehail",
    "private":          "Private Car",
    "private transfer": "Private Transfer",
}

ROAD_FACTOR = 1.30          # haversine_km * ROAD_FACTOR ≈ actual road km
FUEL_PRICE_LKR   = 340.0   # LKR per litre petrol
FUEL_KM_PER_LITRE = 12.0   # average fuel efficiency for a typical sedan


def cost_estimate(mode: str, haversine_km: float) -> float:
    """Estimates LKR cost for *mode* given straight-line distance."""
    road_km = haversine_km * ROAD_FACTOR
    key = mode.lower().strip()
    if key == "private":
        fuel_cost = (road_km / FUEL_KM_PER_LITRE) * FUEL_PRICE_LKR
        return max(round(fuel_cost), int(MINIMUM.get("private", 600)))
    rate = RATE.get(key, 15.0)
    minimum = MINIMUM.get(key, 150.0)
    return max(round(road_km * rate), minimum)


def duration_estimate(mode: str, haversine_km: float) -> float:
    """Estimates travel time (hours) for *mode* given straight-line distance."""
    road_km = haversine_km * ROAD_FACTOR
    key = mode.lower().strip()
    speed = SPEED_KMH.get(key, 45.0)
    buffer = BUFFER_H.get(key, 0.5)
    return round((road_km / speed) + buffer, 1)


def cost_from_road_km(mode: str, road_km: float) -> float:
    """Estimates LKR cost for *mode* given actual road distance (from Directions API)."""
    key = mode.lower().strip()
    if key == "private":
        fuel_cost = (road_km / FUEL_KM_PER_LITRE) * FUEL_PRICE_LKR
        return max(round(fuel_cost), int(MINIMUM.get("private", 600)))
    rate = RATE.get(key, 15.0)
    minimum = MINIMUM.get(key, 150.0)
    return max(round(road_km * rate), minimum)


def duration_from_road_km(mode: str, road_km: float) -> float:
    """Estimates travel time (hours) for *mode* given actual road distance (from Directions API)."""
    key = mode.lower().strip()
    speed = SPEED_KMH.get(key, 45.0)
    buffer = BUFFER_H.get(key, 0.5)
    return round((road_km / speed) + buffer, 1)
