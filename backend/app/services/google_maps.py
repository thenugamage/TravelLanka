import googlemaps
from app.core import config
import logging

logger = logging.getLogger(__name__)


class GoogleMapsService:
    def __init__(self):
        self.api_key = config.GOOGLE_MAP_BACKEND_KEY
        self.client = googlemaps.Client(key=self.api_key)

    def get_place_details(self, place_id: str):
        """Lightweight place fetch — name, rating, status, photo, address, URL."""
        try:
            fields = ["name", "rating", "business_status", "photo",
                      "formatted_address", "url"]
            result = self.client.place(place_id=place_id, fields=fields)
            return result.get("result")
        except Exception as e:
            logger.error("Error fetching place details: %s", e)
            return None

    def get_full_place_details(self, place_id: str):
        """
        Full place details for the /place-details endpoint.
        Includes reviews, opening hours, photos, phone, website, price level.
        """
        try:
            fields = [
                "name", "rating", "user_ratings_total", "business_status",
                "formatted_address", "formatted_phone_number", "website",
                "opening_hours", "photos", "reviews",
                "price_level", "types", "url",
            ]
            result = self.client.place(place_id=place_id, fields=fields)
            return result.get("result")
        except Exception as e:
            logger.error("Error fetching full place details for %s: %s", place_id, e)
            return None

    def get_distance_matrix(self, origins, destinations, mode="driving"):
        """
        Real-time travel time and distance.
        Tries Routes API first (better traffic model, TWO_WHEELER support),
        falls back to legacy Distance Matrix API.
        """
        from app.services.routes_service import routes_service
        result = routes_service.compute_route_matrix(origins, destinations, mode=mode)
        if result is not None:
            return result
        # Legacy fallback — note: legacy API does not support tuk/TWO_WHEELER
        legacy_mode = "driving" if mode in ("tuk", "tuk_tuk") else mode
        try:
            return self.client.distance_matrix(
                origins=origins,
                destinations=destinations,
                mode=legacy_mode,
                departure_time="now",
            )
        except Exception as e:
            logger.error("Distance Matrix API fallback error: %s", e)
            return None

    def get_directions(
        self,
        origin: str,
        destination: str,
        mode: str = "driving",
        waypoints: list | None = None,
    ):
        """
        Full route directions including encoded polyline and step details.
        Tries Routes API first (supports tuk/TWO_WHEELER, higher-precision
        polylines), falls back to legacy Directions API.
        Returns a list of normalised route dicts; callers should use routes[0].
        """
        from app.services.routes_service import routes_service
        result = routes_service.compute_routes(origin, destination, mode=mode, waypoints=waypoints)
        if result is not None:
            return result
        # Legacy fallback — does not support tuk/TWO_WHEELER
        legacy_mode = "driving" if mode in ("tuk", "tuk_tuk") else mode
        try:
            kwargs: dict = dict(
                origin=origin,
                destination=destination,
                mode=legacy_mode,
                alternatives=False,
            )
            if waypoints:
                kwargs["waypoints"] = waypoints
            if legacy_mode in ("driving", "transit"):
                kwargs["departure_time"] = "now"
            result = self.client.directions(**kwargs)
            return result if result else None
        except Exception as e:
            logger.error("Directions API fallback error (%s→%s, mode=%s): %s", origin, destination, mode, e)
            return None


google_maps_service = GoogleMapsService()
