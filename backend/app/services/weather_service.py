"""
OpenWeather Current Weather API integration.

Results are cached in memory for 10 minutes — enough freshness for trip
planning without hammering the free-tier rate limit.
"""
from __future__ import annotations

import logging
import time
from typing import Dict, Optional, Tuple

import requests

from app.core.config import OPENWEATHER_API_KEY

logger = logging.getLogger(__name__)

_BASE = "https://api.openweathermap.org/data/2.5/weather"

# Cache: (lat_r2, lng_r2) → (unix_timestamp, result_dict)
_CACHE: Dict[Tuple, Tuple[float, dict]] = {}
_CACHE_TTL = 600  # 10 minutes

# Conditions that mean outdoor plans should be reconsidered
_INDOOR_CONDITIONS = {"rain", "drizzle", "thunderstorm", "snow", "squall", "tornado"}


def _cache_key(lat: float, lng: float) -> Tuple:
    return (round(lat, 2), round(lng, 2))


def get_weather(lat: float, lng: float) -> Optional[dict]:
    """
    Return current weather for (lat, lng).

    Keys: temperature, feels_like, humidity, condition, description,
          icon, wind_speed, city
    Returns None if the API key is missing or the request fails.
    """
    key = _cache_key(lat, lng)
    entry = _CACHE.get(key)
    if entry and (time.time() - entry[0]) < _CACHE_TTL:
        return entry[1]

    if not OPENWEATHER_API_KEY:
        logger.warning("OPENWEATHER_API_KEY not configured — weather unavailable")
        return None

    try:
        resp = requests.get(
            _BASE,
            params={
                "lat": lat,
                "lon": lng,
                "appid": OPENWEATHER_API_KEY,
                "units": "metric",
            },
            timeout=8,
        )
        if resp.status_code != 200:
            logger.error("OpenWeather %s: %s", resp.status_code, resp.text[:200])
            return None

        data = resp.json()
        result = {
            "temperature": data.get("main", {}).get("temp"),
            "feels_like": data.get("main", {}).get("feels_like"),
            "humidity": data.get("main", {}).get("humidity"),
            "condition": data.get("weather", [{}])[0].get("main", ""),
            "description": data.get("weather", [{}])[0].get("description", ""),
            "icon": data.get("weather", [{}])[0].get("icon", ""),
            "wind_speed": data.get("wind", {}).get("speed"),
            "city": data.get("name", ""),
        }
        _CACHE[key] = (time.time(), result)
        return result
    except Exception as exc:
        logger.error("OpenWeather request failed: %s", exc)
        return None


def is_outdoor_friendly(weather: Optional[dict]) -> bool:
    """True when current conditions are suitable for outdoor activities."""
    if not weather:
        return True  # assume fine when data is unavailable
    condition = (weather.get("condition") or "").lower()
    return not any(bad in condition for bad in _INDOOR_CONDITIONS)
