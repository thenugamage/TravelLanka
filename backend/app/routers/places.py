"""
Places & Discovery router.

Endpoints:
  GET  /places/nearby              — all nearby categories for a user location
  GET  /places/details/{place_id}  — full place info (reviews, hours, photos)
  GET  /places/distance            — point-to-point distance & travel time
  GET  /places/weather             — current weather at (lat, lng)
  POST /places/smart-planner       — weather-aware day plan with food
  POST /places/trip-distance       — total distance for an ordered location list
"""
from __future__ import annotations

import logging

from fastapi import APIRouter, HTTPException, Query

from app.core.config import GOOGLE_MAP_BACKEND_KEY
from app.schemas.places import (
    DirectionsResponse,
    DistanceResponse,
    NearbyPlaceOut,
    NearbyPlacesResponse,
    PlaceDetailsResponse,
    PlaceReview,
    SmartPlaceSummary,
    SmartPlannerRequest,
    SmartPlannerResponse,
    TransitStep,
    TripDistanceRequest,
    TripDistanceResponse,
    TripLeg,
    WeatherResponse,
)
from app.services.google_maps import google_maps_service
from app.services.nearby_service import fetch_all_nearby, fetch_venue_here
from app.services.smart_planner_service import plan_smart_dayout
from app.services.weather_service import get_weather, is_outdoor_friendly

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/places", tags=["Places & Discovery"])


# ── helpers ───────────────────────────────────────────────────────────────────

def _to_nearby_out(places) -> list[NearbyPlaceOut]:
    return [
        NearbyPlaceOut(
            place_id=p.place_id,
            name=p.name,
            lat=p.lat,
            lng=p.lng,
            rating=p.rating,
            user_ratings_total=p.user_ratings_total,
            price_level=p.price_level,
            open_now=p.open_now,
            types=p.types,
            vicinity=p.vicinity,
            photo_url=p.photo_url,
            business_status=p.business_status,
        )
        for p in places
    ]


def _weather_to_schema(w: dict) -> WeatherResponse:
    return WeatherResponse(
        temperature=w.get("temperature"),
        feels_like=w.get("feels_like"),
        humidity=w.get("humidity"),
        condition=w.get("condition"),
        description=w.get("description"),
        icon=w.get("icon"),
        wind_speed=w.get("wind_speed"),
        city=w.get("city"),
        is_outdoor_friendly=is_outdoor_friendly(w),
    )


# ── 1. Nearby Places ──────────────────────────────────────────────────────────

@router.get("/nearby", response_model=NearbyPlacesResponse)
def get_nearby_places(
    lat: float = Query(..., description="User latitude"),
    lng: float = Query(..., description="User longitude"),
    radius: int = Query(3000, ge=500, le=50000, description="Search radius in metres"),
    min_rating: float = Query(4.0, ge=0.0, le=5.0, description="Minimum rating filter"),
):
    """
    Return all nearby place categories for a given user location.
    Restaurants are the primary focus; other categories (attractions, parks,
    shopping, hospitals, police, pharmacies) are also returned.
    """
    results = fetch_all_nearby(lat, lng, radius=radius, min_rating=min_rating)
    return NearbyPlacesResponse(
        restaurants=_to_nearby_out(results.get("restaurants", [])),
        attractions=_to_nearby_out(results.get("attractions", [])),
        shopping=_to_nearby_out(results.get("shopping", [])),
        parks=_to_nearby_out(results.get("parks", [])),
        hospitals=_to_nearby_out(results.get("hospitals", [])),
        police=_to_nearby_out(results.get("police", [])),
        pharmacies=_to_nearby_out(results.get("pharmacies", [])),
    )


# ── 2. Venue Here (I am at …) ─────────────────────────────────────────────────

@router.get("/here")
def get_venue_here(
    lat: float = Query(..., description="User latitude"),
    lng: float = Query(..., description="User longitude"),
):
    """
    Identify the specific venue the user is physically standing at.

    Searches a tight 100 m radius and returns the closest named place with a
    human-readable type label (hotel, restaurant, café, attraction …).
    Used to power the AI chat context line "I am currently at [Venue]".
    Returns {"found": false} when no venue is detected within range.
    """
    result = fetch_venue_here(lat, lng)
    if result is None:
        return {"found": False}
    return {"found": True, "name": result["name"], "type": result.get("type")}


# ── 3. Place Details ──────────────────────────────────────────────────────────

@router.get("/details/{place_id}", response_model=PlaceDetailsResponse)
def get_place_details(place_id: str):
    """
    Return full details for a Google Place ID: reviews, opening hours, photos.
    """
    details = google_maps_service.get_full_place_details(place_id)
    if not details:
        raise HTTPException(status_code=404, detail="Place not found")

    # Build photo URLs (capped at 5 to manage cost)
    photos = details.get("photos", [])
    photo_urls = [
        (
            f"https://maps.googleapis.com/maps/api/place/photo"
            f"?maxwidth=800&photoreference={p['photo_reference']}"
            f"&key={GOOGLE_MAP_BACKEND_KEY}"
        )
        for p in photos[:5]
        if p.get("photo_reference")
    ]

    reviews_raw = details.get("reviews", [])
    reviews = [
        PlaceReview(
            author_name=r.get("author_name"),
            rating=float(r["rating"]) if r.get("rating") is not None else None,
            text=r.get("text"),
            relative_time=r.get("relative_time_description"),
        )
        for r in reviews_raw[:5]
    ]

    hours = details.get("opening_hours", {}) or {}
    return PlaceDetailsResponse(
        place_id=place_id,
        name=details.get("name"),
        rating=details.get("rating"),
        user_ratings_total=details.get("user_ratings_total"),
        formatted_address=details.get("formatted_address"),
        phone_number=details.get("formatted_phone_number"),
        website=details.get("website"),
        opening_hours=hours.get("weekday_text"),
        open_now=hours.get("open_now"),
        reviews=reviews,
        photo_urls=photo_urls,
        google_maps_url=details.get("url"),
        price_level=details.get("price_level"),
        types=details.get("types", []),
        business_status=details.get("business_status"),
    )


# ── 3. Distance & Travel Time ─────────────────────────────────────────────────

@router.get("/distance", response_model=DistanceResponse)
def get_distance(
    origin_lat: float = Query(...),
    origin_lng: float = Query(...),
    dest_lat: float = Query(...),
    dest_lng: float = Query(...),
    mode: str = Query("driving", description="driving | walking | transit | bicycling | tuk"),
):
    """
    Return real-time distance (km) and travel time (minutes) between two points.
    Uses Google Distance Matrix API with live traffic data.
    """
    origin = f"{origin_lat},{origin_lng}"
    destination = f"{dest_lat},{dest_lng}"

    matrix = google_maps_service.get_distance_matrix([origin], [destination], mode=mode)
    if not matrix:
        raise HTTPException(status_code=503, detail="Distance service unavailable")

    try:
        element = matrix["rows"][0]["elements"][0]
    except (KeyError, IndexError):
        raise HTTPException(status_code=503, detail="Unexpected distance matrix format")

    if element.get("status") != "OK":
        raise HTTPException(
            status_code=400,
            detail=f"Route calculation failed: {element.get('status')}",
        )

    return DistanceResponse(
        origin=origin,
        destination=destination,
        distance_km=round(element["distance"]["value"] / 1000, 2),
        duration_minutes=round(element["duration"]["value"] / 60, 1),
        distance_text=element["distance"]["text"],
        duration_text=element["duration"]["text"],
        mode=mode,
    )


# ── 4. Weather ────────────────────────────────────────────────────────────────

@router.get("/weather", response_model=WeatherResponse)
def get_weather_endpoint(
    lat: float = Query(..., description="Latitude"),
    lng: float = Query(..., description="Longitude"),
):
    """
    Return current weather conditions from OpenWeather API.
    Includes temperature, humidity, condition, and an outdoor-friendly flag.
    """
    weather = get_weather(lat, lng)
    if not weather:
        return WeatherResponse(available=False)
    return _weather_to_schema(weather)


# ── 5. Smart Day-Out Planner ──────────────────────────────────────────────────

@router.post("/smart-planner", response_model=SmartPlannerResponse)
def smart_planner(req: SmartPlannerRequest):
    """
    Weather-aware day plan built entirely from real API data (no AI generation).

    - Fetches live weather at starting location.
    - Rain → prioritises indoor venues.
    - Clear → prioritises outdoor attractions and parks.
    - Always includes up to 5 nearby restaurants.
    - Filters out places that push total travel time over max_travel_hours.
    """
    result = plan_smart_dayout(req.lat, req.lng, req.max_travel_hours)

    weather_out = _weather_to_schema(result.weather) if result.weather else None

    def _to_summary(places) -> list[SmartPlaceSummary]:
        return [
            SmartPlaceSummary(
                place_id=p.place_id,
                name=p.name,
                lat=p.lat,
                lng=p.lng,
                category=p.category,
                rating=p.rating,
                price_level=p.price_level,
                open_now=p.open_now,
                photo_url=p.photo_url,
                vicinity=p.vicinity,
                types=p.types,
            )
            for p in places
        ]

    return SmartPlannerResponse(
        weather=weather_out,
        weather_explanation=result.weather_explanation,
        places_to_visit=_to_summary(result.places_to_visit),
        recommended_restaurants=_to_summary(result.recommended_restaurants),
        travel_time_minutes=result.travel_time_minutes,
        total_places=result.total_places,
    )


# ── 6. Directions (polyline + optional transit steps) ─────────────────────────

@router.get("/directions", response_model=DirectionsResponse)
def get_directions(
    origin_lat: float = Query(...),
    origin_lng: float = Query(...),
    dest_lat: float = Query(...),
    dest_lng: float = Query(...),
    mode: str = Query("driving", description="driving | walking | transit | bicycling | tuk"),
):
    """
    Return route directions including the encoded polyline for map rendering.

    Use mode=transit to get step-by-step bus/train transit info for a route.
    Use mode=tuk for TWO_WHEELER routing — routes through smaller roads and
    lanes that cars cannot use, giving accurate tuk-tuk distances in Sri Lanka.
    The polyline field contains a Google-encoded polyline string that can be
    decoded in the Flutter app to draw the exact road path on the map.
    """
    origin = f"{origin_lat},{origin_lng}"
    destination = f"{dest_lat},{dest_lng}"

    routes = google_maps_service.get_directions(origin, destination, mode=mode)
    if not routes:
        raise HTTPException(status_code=503, detail="Directions service unavailable")

    route = routes[0]
    leg = route["legs"][0]
    dist_m: int = leg["distance"]["value"]
    dur_s: int = leg["duration"]["value"]
    polyline: str = route["overview_polyline"]["points"]

    transit_steps: list[TransitStep] = []
    if mode == "transit":
        for step in leg.get("steps", []):
            if step.get("travel_mode") != "TRANSIT":
                continue
            td = step.get("transit_details", {})
            line = td.get("line", {})
            vehicle = line.get("vehicle", {})
            transit_steps.append(TransitStep(
                instruction=step.get("html_instructions"),
                distance_text=step.get("distance", {}).get("text"),
                duration_text=step.get("duration", {}).get("text"),
                vehicle_type=vehicle.get("type"),
                line_name=line.get("short_name") or line.get("name"),
                departure_stop=td.get("departure_stop", {}).get("name"),
                arrival_stop=td.get("arrival_stop", {}).get("name"),
                num_stops=td.get("num_stops"),
            ))

    return DirectionsResponse(
        origin=origin,
        destination=destination,
        distance_km=round(dist_m / 1000, 2),
        duration_minutes=round(dur_s / 60, 1),
        distance_text=leg["distance"]["text"],
        duration_text=leg["duration"]["text"],
        mode=mode,
        polyline=polyline,
        transit_steps=transit_steps,
    )


# ── 7. Multi-Location Trip Distance ───────────────────────────────────────────

@router.post("/trip-distance", response_model=TripDistanceResponse)
def calculate_trip_distance(req: TripDistanceRequest):
    """
    Calculate total distance, duration, and route polyline for an ordered
    list of locations.

    Uses the Directions API with waypoints (single API call) so the response
    includes the full encoded route polyline.  Falls back to individual
    Distance Matrix calls if the Directions API is unavailable.
    """
    locs = req.locations
    origin = f"{locs[0].lat},{locs[0].lng}"
    destination = f"{locs[-1].lat},{locs[-1].lng}"
    waypoints = [f"{l.lat},{l.lng}" for l in locs[1:-1]] if len(locs) > 2 else None

    legs: list[TripLeg] = []
    total_dist_m = 0.0
    total_dur_s = 0.0
    route_polyline: str | None = None

    # ── Primary: Directions API (single call, returns polyline) ────────────
    routes = google_maps_service.get_directions(
        origin, destination, mode="driving", waypoints=waypoints
    )
    if routes:
        route = routes[0]
        route_polyline = route["overview_polyline"]["points"]
        for i, leg_data in enumerate(route["legs"]):
            dist_m = leg_data["distance"]["value"]
            dur_s = leg_data["duration"]["value"]
            total_dist_m += dist_m
            total_dur_s += dur_s
            legs.append(TripLeg(
                from_name=locs[i].name,
                to_name=locs[i + 1].name,
                distance_km=round(dist_m / 1000, 2),
                duration_minutes=round(dur_s / 60, 1),
                distance_text=leg_data["distance"]["text"],
                duration_text=leg_data["duration"]["text"],
            ))
    else:
        # ── Fallback: Distance Matrix API per leg ──────────────────────────
        logger.warning("Directions API unavailable for trip-distance — falling back to Distance Matrix")
        for i in range(len(locs) - 1):
            a = locs[i]
            b = locs[i + 1]
            leg_kwargs: dict = {"from_name": a.name, "to_name": b.name}
            matrix = google_maps_service.get_distance_matrix(
                [f"{a.lat},{a.lng}"], [f"{b.lat},{b.lng}"]
            )
            if matrix:
                try:
                    element = matrix["rows"][0]["elements"][0]
                    if element.get("status") == "OK":
                        dist_m = element["distance"]["value"]
                        dur_s = element["duration"]["value"]
                        total_dist_m += dist_m
                        total_dur_s += dur_s
                        leg_kwargs["distance_km"] = round(dist_m / 1000, 2)
                        leg_kwargs["duration_minutes"] = round(dur_s / 60, 1)
                        leg_kwargs["distance_text"] = element["distance"]["text"]
                        leg_kwargs["duration_text"] = element["duration"]["text"]
                except (KeyError, IndexError) as exc:
                    logger.warning("Leg %d matrix parse error: %s", i, exc)
            legs.append(TripLeg(**leg_kwargs))

    return TripDistanceResponse(
        total_distance_km=round(total_dist_m / 1000, 2),
        total_duration_minutes=round(total_dur_s / 60, 1),
        legs=legs,
        route_polyline=route_polyline,
    )
