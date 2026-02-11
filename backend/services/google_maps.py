"""
Optional Google Maps Integration (Week 4).
Only activated if GOOGLE_MAPS_API_KEY is provided.
Falls back to routing.py if not available.
"""
import os
from typing import Dict, Any, Optional, Tuple
from dotenv import load_dotenv

load_dotenv()

GOOGLE_MAPS_API_KEY = os.getenv("GOOGLE_MAPS_API_KEY")


class GoogleMapsService:
    """
    Optional Google Maps API integration for real-world routing.
    
    ACADEMIC NOTE: This is a clean abstraction pattern.
    System works without Google Maps (using haversine fallback).
    If API key is provided, we get more accurate distances/times.
    """
    
    def __init__(self):
        """Initialize Google Maps client if API key available."""
        self.client = None
        self.enabled = False
        
        if GOOGLE_MAPS_API_KEY:
            try:
                import googlemaps
                self.client = googlemaps.Client(key=GOOGLE_MAPS_API_KEY)
                self.enabled = True
                print("✓ Google Maps API enabled")
            except ImportError:
                print("⚠ googlemaps package not installed. Run: pip install googlemaps")
            except Exception as e:
                print(f"⚠ Google Maps initialization failed: {e}")
    
    def is_enabled(self) -> bool:
        """Check if Google Maps is available."""
        return self.enabled
    
    def get_distance_matrix(
        self,
        origin_coords: Tuple[float, float],
        destination_coords: Tuple[float, float],
        mode: str = "driving"
    ) -> Optional[Dict[str, Any]]:
        """
        Get distance and duration from Google Maps Distance Matrix API.
        
        Args:
            origin_coords: (latitude, longitude) tuple
            destination_coords: (latitude, longitude) tuple
            mode: "driving", "transit", or "walking"
        
        Returns:
            Dict with distance_km, duration_minutes, or None if failed
        """
        if not self.enabled:
            return None
        
        try:
            # Convert mode to Google Maps format
            gmap_mode = self._convert_mode(mode)
            
            # Call Distance Matrix API
            result = self.client.distance_matrix(
                origins=[origin_coords],
                destinations=[destination_coords],
                mode=gmap_mode
            )
            
            if result['status'] == 'OK':
                element = result['rows'][0]['elements'][0]
                
                if element['status'] == 'OK':
                    distance_meters = element['distance']['value']
                    duration_seconds = element['duration']['value']
                    
                    return {
                        'distance_km': distance_meters / 1000.0,
                        'duration_minutes': duration_seconds / 60,
                        'source': 'google_maps'
                    }
            
            return None
            
        except Exception as e:
            print(f"Google Maps API error: {e}")
            return None
    
    def get_route_estimate(
        self,
        origin_lat: float,
        origin_lng: float,
        dest_lat: float,
        dest_lng: float,
        transport_mode: str = "private_car"
    ) -> Optional[Dict[str, Any]]:
        """
        Get route estimate including distance and time.
        
        Args:
            origin_lat, origin_lng: Origin coordinates
            dest_lat, dest_lng: Destination coordinates
            transport_mode: Transport mode (bus, train, private_car, etc.)
        
        Returns:
            Route data or None
        """
        origin = (origin_lat, origin_lng)
        destination = (dest_lat, dest_lng)
        
        # Map transport mode to Google Maps mode
        mode = "driving" if transport_mode in ["private_car", "bus"] else "transit"
        
        result = self.get_distance_matrix(origin, destination, mode)
        
        if result:
            # Estimate cost based on distance
            distance_km = result['distance_km']
            cost_per_km = self._get_cost_per_km(transport_mode)
            min_fare = self._get_min_fare(transport_mode)
            
            result['cost_per_person'] = max(int(distance_km * cost_per_km), min_fare)
            result['mode'] = transport_mode
        
        return result
    
    def _convert_mode(self, mode: str) -> str:
        """Convert our mode to Google Maps mode."""
        mode_mapping = {
            "driving": "driving",
            "transit": "transit",
            "walking": "walking",
            "bus": "transit",
            "train": "transit",
            "private_car": "driving",
            "tuk_tuk": "driving",
            "mixed": "driving"
        }
        return mode_mapping.get(mode, "driving")
    
    def _get_cost_per_km(self, mode: str) -> float:
        """Get cost per km for mode (LKR)."""
        costs = {
            "bus": 5,
            "train": 3,
            "private_car": 15,
            "tuk_tuk": 50,
            "mixed": 10
        }
        return costs.get(mode, 10)
    
    def _get_min_fare(self, mode: str) -> int:
        """Get minimum fare for mode (LKR)."""
        min_fares = {
            "bus": 50,
            "train": 30,
            "private_car": 500,
            "tuk_tuk": 200,
            "mixed": 150
        }
        return min_fares.get(mode, 100)


# Global instance
google_maps_service = GoogleMapsService()


def get_google_maps_service() -> GoogleMapsService:
    """Get the Google Maps service singleton."""
    return google_maps_service
