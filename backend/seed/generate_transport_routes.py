"""
Transport Routes Seed Data Generator (Week 4).
Programmatically generates realistic transport routes between Sri Lankan destinations.
"""
import psycopg2
from psycopg2.extras import execute_values
import math
import os
from dotenv import load_dotenv

load_dotenv()

# Database connection
DATABASE_URL = os.getenv("DATABASE_URL", "postgresql://postgres:password@localhost/travellanka_db")

# Transport modes with average speeds (km/h) and cost per km (LKR)
TRANSPORT_MODES = {
    "bus": {"speed_kmh": 40, "cost_per_km": 5, "frequency": "high"},
    "train": {"speed_kmh": 35, "cost_per_km": 3, "frequency": "medium"},
    "private_car": {"speed_kmh": 50, "cost_per_km": 15, "frequency": "always"},
    "tuk_tuk": {"speed_kmh": 30, "cost_per_km": 50, "frequency": "high"}
}

# Region definitions for clustering
REGIONS = {
    "colombo_west": {"lat_range": (6.0, 7.5), "lng_range": (79.5, 80.5)},
    "south_coast": {"lat_range": (5.9, 6.5), "lng_range": (79.8, 81.0)},
    "hill_country": {"lat_range": (6.5, 7.5), "lng_range": (80.5, 81.2)},
    "cultural_triangle": {"lat_range": (7.5, 8.5), "lng_range": (80.0, 81.5)},
    "east_coast": {"lat_range": (6.5, 9.0), "lng_range": (81.0, 82.0)},
    "north": {"lat_range": (8.5, 10.0), "lng_range": (79.8, 80.5)}
}


def haversine_distance(lat1, lon1, lat2, lon2):
    """
    Calculate the great circle distance between two points on Earth.
    Returns distance in kilometers.
    """
    # Convert to radians
    lat1, lon1, lat2, lon2 = map(math.radians, [lat1, lon1, lat2, lon2])
    
    # Haversine formula
    dlat = lat2 - lat1
    dlon = lon2 - lon1
    a = math.sin(dlat/2)**2 + math.cos(lat1) * math.cos(lat2) * math.sin(dlon/2)**2
    c = 2 * math.asin(math.sqrt(a))
    
    # Earth radius in kilometers
    r = 6371
    
    return c * r


def calculate_route_metrics(distance_km, mode):
    """Calculate duration and cost for a given distance and transport mode."""
    mode_info = TRANSPORT_MODES[mode]
    
    # Duration in minutes (with buffer for stops)
    base_duration = (distance_km / mode_info["speed_kmh"]) * 60
    buffer = 1.15 if mode in ["bus", "train"] else 1.05  # 15% buffer for public, 5% for private
    duration_minutes = int(base_duration * buffer)
    
    # Cost per person
    base_cost = distance_km * mode_info["cost_per_km"]
    # Add minimum fare for short distances
    min_fare = {"bus": 50, "train": 30, "private_car": 500, "tuk_tuk": 200}
    cost_per_person = max(int(base_cost), min_fare[mode])
    
    return duration_minutes, cost_per_person, mode_info["frequency"]


def should_create_route(dist_km, dest1_cat, dest2_cat):
    """
    Determine if route should be created based on distance and categories.
    Prioritize tourist routes and reasonable distances.
    """
    # Don't create routes for very short distances (< 10km)
    if dist_km < 10:
        return False
    
    # Prioritize routes under 250km
    if dist_km > 250:
        # Only create if both are major destinations
        major_categories = ["historical", "cultural", "wildlife", "city"]
        if dest1_cat not in major_categories or dest2_cat not in major_categories:
            return False
    
    # Don't create routes over 400km
    if dist_km > 400:
        return False
    
    return True


def determine_available_modes(distance_km, dest1_cat, dest2_cat):
    """Determine which transport modes are realistic for this route."""
    modes = []
    
    # Private car always available
    modes.append("private_car")
    
    # Bus available for most routes
    if distance_km < 350:
        modes.append("bus")
    
    # Train available for certain corridors (simplified)
    # Main line: Colombo - Kandy - Ella - Badulla
    # Costal line: Colombo - Galle - Matara
    # Northern line: Colombo - Jaffna
    if distance_km < 300:
        modes.append("train")
    
    # Tuk-tuk only for short distances
    if distance_km < 50:
        modes.append("tuk_tuk")
    
    return modes


def generate_routes():
    """Generate transport routes between destinations."""
    conn = psycopg2.connect(DATABASE_URL)
    cur = conn.cursor()
    
    # Fetch all destinations
    cur.execute("""
        SELECT id, name, category, latitude, longitude 
        FROM destinations 
        ORDER BY id
    """)
    destinations = cur.fetchall()
    
    print(f"Found {len(destinations)} destinations")
    
    # Generate routes
    routes = []
    route_count = 0
    
    for i, dest1 in enumerate(destinations):
        for j, dest2 in enumerate(destinations):
            if i >= j:  # Skip self and duplicates
                continue
            
            id1, name1, cat1, lat1, lng1 = dest1
            id2, name2, cat2, lat2, lng2 = dest2
            
            # Calculate distance
            distance_km = haversine_distance(lat1, lng1, lat2, lng2)
            
            # Check if route should be created
            if not should_create_route(distance_km, cat1, cat2):
                continue
            
            # Determine available modes
            modes = determine_available_modes(distance_km, cat1, cat2)
            
            # Create route for each mode (bidirectional)
            for mode in modes:
                duration, cost, frequency = calculate_route_metrics(distance_km, mode)
                
                # Origin to destination
                routes.append((id1, id2, mode, duration, cost, frequency))
                # Destination to origin
                routes.append((id2, id1, mode, duration, cost, frequency))
                
                route_count += 2
    
    print(f"Generated {route_count} routes ({len(routes)} total with bidirectional)")
    
    # Clear existing routes
    cur.execute("TRUNCATE TABLE transport_routes CASCADE")
    
    # Insert routes
    execute_values(
        cur,
        """
        INSERT INTO transport_routes 
        (origin_destination_id, destination_id, transport_mode, duration_minutes, cost_per_person, frequency)
        VALUES %s
        """,
        routes
    )
    
    conn.commit()
    cur.close()
    conn.close()
    
    print(f"Successfully inserted {len(routes)} transport routes")
    return len(routes)


if __name__ == "__main__":
    print("Generating transport routes...")
    count = generate_routes()
    print(f"\n✅ Complete! Generated {count} transport routes")
