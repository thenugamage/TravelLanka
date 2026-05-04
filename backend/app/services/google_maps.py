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
        """Real-time travel time and distance with traffic data."""
        try:
            matrix = self.client.distance_matrix(
                origins=origins,
                destinations=destinations,
                mode=mode,
                departure_time="now",
            )
            return matrix
        except Exception as e:
            logger.error("Error fetching distance matrix: %s", e)
            return None


google_maps_service = GoogleMapsService()
