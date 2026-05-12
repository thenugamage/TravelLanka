"""
Google Routes API client.

Replaces the legacy Directions and Distance Matrix APIs with the newer Routes
API which supports:
  - TWO_WHEELER travel mode (real tuk-tuk / motorcycle routing)
  - Higher-precision polylines (polyline15 vs polyline5)
  - Better traffic modelling with departure_time
  - Field masks — we only pay for the fields we actually use

Both public methods normalise their responses to exactly match the dict
shapes that the legacy Directions / Distance Matrix APIs returned, so all
existing router code continues to work without change.

Travel mode mapping
-------------------
  driving   → DRIVE
  walking   → WALK
  bicycling → BICYCLE
  transit   → TRANSIT
  tuk       → TWO_WHEELER  (routes through smaller roads / lanes)
  tuk_tuk   → TWO_WHEELER
"""
from __future__ import annotations

import logging
from typing import Optional

import httpx

from app.core.config import GOOGLE_MAP_BACKEND_KEY

logger = logging.getLogger(__name__)

_BASE = "https://routes.googleapis.com"

_TRAVEL_MODE: dict[str, str] = {
    "driving":   "DRIVE",
    "walking":   "WALK",
    "bicycling": "BICYCLE",
    "transit":   "TRANSIT",
    "tuk":       "TWO_WHEELER",
    "tuk_tuk":   "TWO_WHEELER",
}

# Only request the fields we actually use — keeps per-call cost low.
_ROUTE_FIELDS = (
    "routes.distanceMeters,"
    "routes.duration,"
    "routes.polyline.encodedPolyline,"
    "routes.legs.distanceMeters,"
    "routes.legs.duration,"
    "routes.legs.steps.distanceMeters,"
    "routes.legs.steps.duration,"
    "routes.legs.steps.navigationInstruction,"
    "routes.legs.steps.transitDetails"
)
_MATRIX_FIELDS = "originIndex,destinationIndex,duration,distanceMeters,condition"


# ── helpers ───────────────────────────────────────────────────────────────────

def _parse_s(duration_str: str) -> int:
    """Parse Routes API duration string '1234s' → int seconds."""
    try:
        return int(str(duration_str).rstrip("s"))
    except (ValueError, AttributeError):
        return 0


def _fmt_dist(meters: int) -> str:
    km = meters / 1000
    return f"{km:.1f} km" if km >= 1 else f"{meters} m"


def _fmt_dur(seconds: int) -> str:
    if seconds < 3600:
        m = max(1, seconds // 60)
        return f"{m} min{'s' if m != 1 else ''}"
    h = seconds // 3600
    m = (seconds % 3600) // 60
    if m == 0:
        return f"{h} hr{'s' if h != 1 else ''}"
    return f"{h} hr{'s' if h != 1 else ''} {m} min{'s' if m != 1 else ''}"


def _make_location(lat: float, lng: float) -> dict:
    return {"location": {"latLng": {"latitude": lat, "longitude": lng}}}


def _parse_coord(coord_str: str) -> tuple[float, float]:
    lat_s, lng_s = coord_str.split(",", 1)
    return float(lat_s), float(lng_s)


# ── response normalisation ─────────────────────────────────────────────────────

def _normalise_step(step: dict) -> dict:
    dist_m = step.get("distanceMeters", 0)
    dur_s  = _parse_s(step.get("duration", "0s"))
    td     = step.get("transitDetails")

    out: dict = {
        "travel_mode": "TRANSIT" if td else "DRIVING",
        "distance":    {"value": dist_m, "text": _fmt_dist(dist_m)},
        "duration":    {"value": dur_s,  "text": _fmt_dur(dur_s)},
        "html_instructions": (step.get("navigationInstruction") or {}).get("instructions", ""),
    }

    if td:
        stop   = td.get("stopDetails", {})
        line   = td.get("transitLine", {})
        vehicle = line.get("vehicle", {})
        out["transit_details"] = {
            "line": {
                "short_name": line.get("nameShort") or line.get("name", ""),
                "name":       line.get("name", ""),
                "vehicle":    {"type": vehicle.get("type", "")},
            },
            "departure_stop": {"name": (stop.get("departureStop") or {}).get("name", "")},
            "arrival_stop":   {"name": (stop.get("arrivalStop")   or {}).get("name", "")},
            "num_stops":      td.get("stopCount"),
        }

    return out


def _normalise_route(raw_route: dict) -> dict:
    """
    Normalise a single Routes API route object to the Directions-API shape:
      { legs: [{distance, duration, steps}], overview_polyline: {points} }
    """
    legs_out = []
    for leg in raw_route.get("legs", []):
        dist_m = leg.get("distanceMeters", 0)
        dur_s  = _parse_s(leg.get("duration", "0s"))
        steps  = [_normalise_step(s) for s in leg.get("steps", [])]
        legs_out.append({
            "distance": {"value": dist_m, "text": _fmt_dist(dist_m)},
            "duration": {"value": dur_s,  "text": _fmt_dur(dur_s)},
            "steps":    steps,
        })

    return {
        "legs": legs_out,
        "overview_polyline": {
            "points": raw_route.get("polyline", {}).get("encodedPolyline", "")
        },
    }


def _normalise_matrix(elements: list[dict], n_origins: int, n_dests: int) -> dict:
    """
    Normalise the Routes API matrix (flat list keyed by originIndex /
    destinationIndex) to the Distance-Matrix-API shape:
      { rows: [{ elements: [{status, distance, duration}] }] }
    """
    grid: list[list[Optional[dict]]] = [
        [None] * n_dests for _ in range(n_origins)
    ]

    for el in elements:
        oi = el.get("originIndex", 0)
        di = el.get("destinationIndex", 0)
        condition = el.get("condition", "ROUTE_EXISTS")
        status    = "OK" if condition == "ROUTE_EXISTS" else "ZERO_RESULTS"
        dist_m    = el.get("distanceMeters", 0)
        dur_s     = _parse_s(el.get("duration", "0s"))
        if 0 <= oi < n_origins and 0 <= di < n_dests:
            grid[oi][di] = {
                "status":   status,
                "distance": {"value": dist_m, "text": _fmt_dist(dist_m)},
                "duration": {"value": dur_s,  "text": _fmt_dur(dur_s)},
            }

    rows = [
        {"elements": [cell or {"status": "ZERO_RESULTS"} for cell in row]}
        for row in grid
    ]
    return {"rows": rows}


# ── service class ─────────────────────────────────────────────────────────────

class RoutesService:
    def __init__(self) -> None:
        self._key = GOOGLE_MAP_BACKEND_KEY
        self._base_headers = {
            "Content-Type":  "application/json",
            "X-Goog-Api-Key": self._key or "",
        }

    # ── compute routes ────────────────────────────────────────────────────────

    def compute_routes(
        self,
        origin: str,
        destination: str,
        mode: str = "driving",
        waypoints: list[str] | None = None,
    ) -> list[dict] | None:
        """
        Fetch a route from the Routes API and return a list of normalised route
        dicts (same shape as Directions API).  Returns None on any error.

        Supported modes: driving, walking, bicycling, transit, tuk, tuk_tuk.
        """
        if not self._key:
            return None

        o_lat, o_lng = _parse_coord(origin)
        d_lat, d_lng = _parse_coord(destination)
        travel_mode  = _TRAVEL_MODE.get(mode.lower(), "DRIVE")

        body: dict = {
            "origin":      _make_location(o_lat, o_lng),
            "destination": _make_location(d_lat, d_lng),
            "travelMode":  travel_mode,
            "computeAlternativeRoutes": False,
            "units": "METRIC",
        }

        if travel_mode in ("DRIVE", "TWO_WHEELER"):
            body["routingPreference"] = "TRAFFIC_AWARE"

        if waypoints:
            body["intermediates"] = [
                _make_location(*_parse_coord(wp)) for wp in waypoints
            ]

        try:
            with httpx.Client(timeout=15) as client:
                resp = client.post(
                    f"{_BASE}/directions/v2:computeRoutes",
                    headers={**self._base_headers, "X-Goog-FieldMask": _ROUTE_FIELDS},
                    json=body,
                )
                resp.raise_for_status()
                raw_routes = resp.json().get("routes", [])
                if not raw_routes:
                    return None
                return [_normalise_route(r) for r in raw_routes]
        except Exception as exc:
            logger.error(
                "Routes API computeRoutes error (mode=%s %s→%s): %s",
                mode, origin, destination, exc,
            )
            return None

    # ── compute route matrix ──────────────────────────────────────────────────

    def compute_route_matrix(
        self,
        origins: list[str],
        destinations: list[str],
        mode: str = "driving",
    ) -> dict | None:
        """
        Fetch a distance/duration matrix from the Routes API and return a
        normalised dict matching the Distance Matrix API shape.
        Returns None on any error.
        """
        if not self._key:
            return None

        travel_mode = _TRAVEL_MODE.get(mode.lower(), "DRIVE")

        body: dict = {
            "origins": [
                {"waypoint": _make_location(*_parse_coord(o))} for o in origins
            ],
            "destinations": [
                {"waypoint": _make_location(*_parse_coord(d))} for d in destinations
            ],
            "travelMode": travel_mode,
        }

        if travel_mode in ("DRIVE", "TWO_WHEELER"):
            body["routingPreference"] = "TRAFFIC_AWARE"

        try:
            with httpx.Client(timeout=15) as client:
                resp = client.post(
                    f"{_BASE}/distanceMatrix/v2:computeRouteMatrix",
                    headers={**self._base_headers, "X-Goog-FieldMask": _MATRIX_FIELDS},
                    json=body,
                )
                resp.raise_for_status()
                elements = resp.json()
                if not isinstance(elements, list):
                    return None
                return _normalise_matrix(elements, len(origins), len(destinations))
        except Exception as exc:
            logger.error(
                "Routes API computeRouteMatrix error (mode=%s, %d×%d): %s",
                mode, len(origins), len(destinations), exc,
            )
            return None


routes_service = RoutesService()
