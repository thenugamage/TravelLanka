import googlemaps
from app.core import config
import logging

logger = logging.getLogger(__name__)

class GoogleMapsService:
    def __init__(self):
        self.client = googlemaps.Client(key=config.GOOGLE_MAP_BACKEND_KEY)

    def get_place_details(self, place_id: str):
        """Fetches details for a specific Google Place ID."""
        try:
            # We use fields to keep costs low
            fields = ['name', 'rating', 'business_status', 'photo', 'formatted_address', 'url']
            result = self.client.place(place_id=place_id, fields=fields)
            return result.get('result')
        except Exception as e:
            logger.error(f"Error fetching place details: {e}")
            return None

    def get_distance_matrix(self, origins, destinations, mode="driving"):
        """Fetches real-time travel time and distance between origins and destinations."""
        try:
            matrix = self.client.distance_matrix(
                origins=origins,
                destinations=destinations,
                mode=mode,
                departure_time="now" # Provides real-time traffic data
            )
            return matrix
        except Exception as e:
            logger.error(f"Error fetching distance matrix: {e}")
            return None

google_maps_service = GoogleMapsService()
