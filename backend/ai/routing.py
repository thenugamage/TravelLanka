"""
Routing and Distance Calculation Module (Week 4).
Provides geographic calculations and route planning utilities.
"""
import math
from typing import Dict, Any, List, Optional, Tuple
from sqlalchemy.orm import Session

from models import Destination, TransportRoute


class RoutingHelper:
    """
    Geographic routing helper with distance and time calculations.
    
    ACADEMIC NOTE: Uses haversine formula for great-circle distance.
    In production, would integrate with Google Maps API for real road distances.
    """
    
    # Average speeds by transport mode (km/h)
    TRANSPORT_SPEEDS = {
        "bus": 40,
        "train": 35,
        "private_car": 50,
        "tuk_tuk": 30,
        "mixed": 45  # Average of available modes
    }
    
    # Cost per km by mode (LKR)
    TRANSPORT_COSTS_PER_KM = {
        "bus": 5,
        "train": 3,
        "private_car": 15,
        "tuk_tuk": 50,
        "mixed": 10  # Average
    }
    
    # Minimum fares (LKR)
    MIN_FARES = {
        "bus": 50,
        "train": 30,
        "private_car": 500,
        "tuk_tuk": 200,
        "mixed": 150
    }
    
    # Sri Lankan regions for geographic clustering
    REGIONS = {
        "colombo_west": {"name": "Colombo & West Coast", "lat": (6.0, 7.5), "lng": (79.5, 80.5)},
        "south_coast": {"name": "South Coast", "lat": (5.9, 6.5), "lng": (79.8, 81.0)},
        "hill_country": {"name": "Hill Country", "lat": (6.5, 7.5), "lng": (80.5, 81.2)},
        "cultural_triangle": {"name": "Cultural Triangle", "lat": (7.5, 8.5), "lng": (80.0, 81.5)},
        "east_coast": {"name": "East Coast", "lat": (6.5, 9.0), "lng": (81.0, 82.0)},
        "north": {"name": "Northern Province", "lat": (8.5, 10.0), "lng": (79.8, 80.5)}
    }
    
    def __init__(self, db: Session):
        """
        Initialize routing helper.
        
        Args:
            db: Database session for querying routes and destinations
        """
        self.db = db
    
    @staticmethod
    def haversine_distance(
        lat1: float, lng1: float, 
        lat2: float, lng2: float
    ) -> float:
        """
        Calculate great-circle distance between two points on Earth.
        
        Args:
            lat1, lng1: First point coordinates
            lat2, lng2: Second point coordinates
        
        Returns:
            Distance in kilometers
        
        ACADEMIC NOTE: Haversine formula for spherical distance calculation.
        Assumes Earth is a perfect sphere (6371 km radius).
        Accurate to within 0.5% for most distances.
        """
        # Convert to radians
        lat1, lng1, lat2, lng2 = map(math.radians, [lat1, lng1, lat2, lng2])
        
        # Haversine formula
        dlat = lat2 - lat1
        dlng = lng2 - lng1
        a = math.sin(dlat/2)**2 + math.cos(lat1) * math.cos(lat2) * math.sin(dlng/2)**2
        c = 2 * math.asin(math.sqrt(a))
        
        # Earth radius in kilometers
        radius_km = 6371.0
        
        return c * radius_km
    
    def get_region(self, lat: float, lng: float) -> Optional[str]:
        """
        Determine which geographic region a point belongs to.
        
        Args:
            lat: Latitude
            lng: Longitude
        
        Returns:
            Region key or None if not in defined regions
        """
        for region_key, region_data in self.REGIONS.items():
            lat_min, lat_max = region_data["lat"]
            lng_min, lng_max = region_data["lng"]
            
            if lat_min <= lat <= lat_max and lng_min <= lng <= lng_max:
                return region_key
        
        return None
    
    def calculate_route(
        self,
        origin_id: int,
        destination_id: int,
        transport_mode: str = "mixed"
    ) -> Dict[str, Any]:
        """
        Calculate route between two destinations.
        
        Priority:
        1. Try Google Maps if available (most accurate)
        2. Try database transport_routes (pre-calculated)
        3. Fall back to haversine calculation
        
        Args:
            origin_id: Origin destination ID
            destination_id: Destination ID
            transport_mode: Preferred transport mode
        
        Returns:
            Route data dict with distance, duration, cost, mode
        """
        # Get destination objects
        origin = self.db.query(Destination).filter(Destination.id == origin_id).first()
        destination = self.db.query(Destination).filter(Destination.id == destination_id).first()
        
        if not origin or not destination:
            return None
        
        # Try Google Maps first if available
        try:
            from services.google_maps import get_google_maps_service
            gmaps = get_google_maps_service()
            
            if gmaps.is_enabled():
                gmap_result = gmaps.get_route_estimate(
                    origin.latitude, origin.longitude,
                    destination.latitude, destination.longitude,
                    transport_mode
                )
                
                if gmap_result:
                    return {
                        "origin_id": origin_id,
                        "destination_id": destination_id,
                        "mode": gmap_result["mode"],
                        "distance_km": gmap_result["distance_km"],
                        "duration_minutes": int(gmap_result["duration_minutes"]),
                        "cost_per_person": gmap_result["cost_per_person"],
                        "frequency": "variable",
                        "source": "google_maps"
                    }
        except Exception as e:
            # Silently fall back if Google Maps fails
            pass
        
        # Try database routes
        db_route = self.db.query(TransportRoute).filter(
            TransportRoute.origin_destination_id == origin_id,
            TransportRoute.destination_id == destination_id,
            TransportRoute.transport_mode == transport_mode
        ).first()
        
        if db_route:
            return {
                "origin_id": origin_id,
                "destination_id": destination_id,
                "mode": db_route.transport_mode,
                "duration_minutes": db_route.duration_minutes,
                "cost_per_person": db_route.cost_per_person,
                "frequency": db_route.frequency,
                "source": "database"
            }
        
        # Fallback: Calculate using haversine
        distance_km = self.haversine_distance(
            origin.latitude, origin.longitude,
            destination.latitude, destination.longitude
        )
        
        # Calculate duration and cost
        duration, cost = self._estimate_duration_cost(distance_km, transport_mode)
        
        return {
            "origin_id": origin_id,
            "destination_id": destination_id,
            "mode": transport_mode,
            "distance_km": round(distance_km, 1),
            "duration_minutes": duration,
            "cost_per_person": cost,
            "frequency": "variable",
            "source": "calculated"
        }
    
    def _estimate_duration_cost(
        self, 
        distance_km: float, 
        mode: str
    ) -> Tuple[int, int]:
        """
        Estimate duration and cost for a given distance and mode.
        
        Args:
            distance_km: Distance in kilometers
            mode: Transport mode
        
        Returns:
            Tuple of (duration_minutes, cost_lkr)
        """
        speed_kmh = self.TRANSPORT_SPEEDS.get(mode, 40)
        cost_per_km = self.TRANSPORT_COSTS_PER_KM.get(mode, 10)
        min_fare = self.MIN_FARES.get(mode, 100)
        
        # Duration with buffer (15% for public transport, 5% for private)
        buffer = 1.15 if mode in ["bus", "train"] else 1.05
        duration_minutes = int((distance_km / speed_kmh) * 60 * buffer)
        
        # Cost with minimum fare
        cost_lkr = max(int(distance_km * cost_per_km), min_fare)
        
        return duration_minutes, cost_lkr
    
    def cluster_destinations_by_region(
        self, 
        destination_ids: List[int]
    ) -> Dict[str, List[int]]:
        """
        Group destinations by geographic region.
        
        Args:
            destination_ids: List of destination IDs
        
        Returns:
            Dict mapping region keys to lists of destination IDs
        """
        clustered = {region: [] for region in self.REGIONS.keys()}
        clustered["other"] = []
        
        for dest_id in destination_ids:
            dest = self.db.query(Destination).filter(Destination.id == dest_id).first()
            if not dest:
                continue
            
            region = self.get_region(dest.latitude, dest.longitude)
            if region:
                clustered[region].append(dest_id)
            else:
                clustered["other"].append(dest_id)
        
        # Remove empty regions
        return {k: v for k, v in clustered.items() if v}
    
    def get_route_summary(
        self, 
        destination_sequence: List[int],
        transport_mode: str = "mixed"
    ) -> Dict[str, Any]:
        """
        Calculate summary for a sequence of destinations.
        
        Args:
            destination_sequence: Ordered list of destination IDs
            transport_mode: Transport mode to use
        
        Returns:
            Summary dict with total distance, duration, cost
        """
        if len(destination_sequence) < 2:
            return {
                "total_distance_km": 0,
                "total_duration_minutes": 0,
                "total_cost_lkr": 0,
                "legs": []
            }
        
        legs = []
        total_distance = 0
        total_duration = 0
        total_cost = 0
        
        for i in range(len(destination_sequence) - 1):
            origin_id = destination_sequence[i]
            dest_id = destination_sequence[i + 1]
            
            route = self.calculate_route(origin_id, dest_id, transport_mode)
            if route:
                legs.append(route)
                total_distance += route.get("distance_km", 0)
                total_duration += route.get("duration_minutes", 0)
                total_cost += route.get("cost_per_person", 0)
        
        return {
            "total_distance_km": round(total_distance, 1),
            "total_duration_minutes": total_duration,
            "total_cost_lkr": total_cost,
            "legs": legs
        }
    
    def find_nearby_destinations(
        self,
        destination_id: int,
        max_distance_km: float = 100,
        limit: int = 10
    ) -> List[Dict[str, Any]]:
        """
        Find destinations within a certain distance.
        
        Args:
            destination_id: Reference destination ID
            max_distance_km: Maximum distance in km
            limit: Maximum number of results
        
        Returns:
            List of nearby destinations with distances
        """
        origin = self.db.query(Destination).filter(Destination.id == destination_id).first()
        if not origin:
            return []
        
        all_destinations = self.db.query(Destination).filter(
            Destination.id != destination_id
        ).all()
        
        nearby = []
        for dest in all_destinations:
            distance = self.haversine_distance(
                origin.latitude, origin.longitude,
                dest.latitude, dest.longitude
            )
            
            if distance <= max_distance_km:
                nearby.append({
                    "destination_id": dest.id,
                    "name": dest.name,
                    "category": dest.category,
                    "distance_km": round(distance, 1)
                })
        
        # Sort by distance and limit
        nearby.sort(key=lambda x: x["distance_km"])
        return nearby[:limit]
