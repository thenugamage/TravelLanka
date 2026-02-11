"""
Rule-Based Itinerary Generator (Week 3 - v1).
Generates structured travel itineraries based on constraints and available destinations.
"""
from typing import Dict, Any, List, Optional
from datetime import datetime, timedelta
from sqlalchemy.orm import Session

from models import Destination, TransportRoute
from config import settings


class ItineraryGenerator:
    """
    Rule-based itinerary generator.
    Creates day-by-day travel plans based on user constraints.
    
    ACADEMIC NOTE: This is v1 - rule-based approach.
    Focus on budget enforcement and geographic realism.
    Future versions may add optimization algorithms.
    """
    
    def __init__(self, db: Session, ai_client=None):
        """
        Initialize itinerary generator.
        
        Args:
            db: Database session for querying destinations
            ai_client: Optional AI client for generating summaries
        """
        self.db = db
        self.ai_client = ai_client
    
    def generate_itinerary(self, constraints: Dict[str, Any]) -> Dict[str, Any]:
        """
        Generate complete itinerary based on constraints.
        
        Args:
            constraints: User constraints dict with budget, duration, interests, etc.
        
        Returns:
            Complete itinerary as JSON dict
        
        ACADEMIC NOTE: Enhanced v2 algorithm (Week 4):
        1. Select destinations matching interests
        2. Cluster by geographic region
        3. Order within regions for geographic realism
        4. Calculate routes using transport_routes table + fallback
        5. Scale budget by group size
        6. Add realistic transport and accommodation
        """
        from ai.routing import RoutingHelper
        
        budget = constraints.get("budget_lkr", 100000)
        duration = constraints.get("duration_days", 5)
        interests = constraints.get("interests", [])
        must_visit = constraints.get("must_visit", [])
        travel_style = constraints.get("travel_style", "moderate")
        accommodation_level = constraints.get("accommodation_level", "midrange")
        start_location = constraints.get("start_location", "Colombo")
        group_size = constraints.get("group_size", 1)
        transport_mode = constraints.get("transport_mode", "mixed")
        
        # Initialize routing helper
        routing_helper = RoutingHelper(self.db)
        
        # Adjust budget for group size (shared costs like accommodation, transport)
        # Solo travel is more expensive per person
        budget_multiplier = 1.0 if group_size == 1 else 0.85  # 15% savings for groups
        effective_budget = budget * budget_multiplier
        
        # Calculate daily budget (reserve 15% buffer)
        daily_budget = (effective_budget * 0.85) / duration
        
        # Select destinations
        selected_destinations = self._select_destinations(
            interests, must_visit, duration, travel_style
        )
        
        if not selected_destinations:
            # Fallback: popular destinations
            selected_destinations = self._get_popular_destinations(duration)
        
        # Cluster destinations by region for geographic realism
        dest_ids = [d.id for d in selected_destinations]
        clustered = routing_helper.cluster_destinations_by_region(dest_ids)
        
        # Order destinations to minimize travel
        ordered_destinations = self._order_destinations_by_region(
            selected_destinations, clustered, start_location
        )
        
        # Generate day-by-day itinerary
        days = []
        current_location = start_location
        current_dest_id = self._find_closest_destination_id(start_location)
        total_cost = 0
        
        for day_num in range(1, duration + 1):
            if day_num - 1 < len(ordered_destinations):
                destination = ordered_destinations[day_num - 1]
            else:
                destination = ordered_destinations[-1]  # Stay at last destination
            
            day_data = self._generate_day(
                day_num=day_num,
                destination=destination,
                current_location=current_location,
                current_dest_id=current_dest_id,
                daily_budget=daily_budget,
                accommodation_level=accommodation_level,
                travel_style=travel_style,
                transport_mode=transport_mode,
                group_size=group_size,
                routing_helper=routing_helper,
                is_last_day=(day_num == duration)
            )
            
            days.append(day_data)
            total_cost += day_data["daily_total"]
            
            # Update current location
            current_location = destination.name
            current_dest_id = destination.id
        
        # Generate summary
        summary = self._generate_summary(days, total_cost, budget)
        
        # Create itinerary title
        title = self._generate_title(duration, interests, must_visit)
        
        return {
            "title": title,
            "total_days": duration,
            "total_cost": int(total_cost),
            "budget": budget,
            "within_budget": total_cost <= budget,
            "group_size": group_size,
            "days": days,
            "summary": summary,
            "constraints_used": constraints
        }
    
    def _select_destinations(
        self, 
        interests: List[str], 
        must_visit: List[str],
        duration: int,
        travel_style: str
    ) -> List[Destination]:
        """
        Select destinations based on interests and preferences.
        
        ACADEMIC NOTE: Uses database query with category matching.
        Could be enhanced with ML-based recommendation in future.
        """
        selected = []
        
        # First, add must-visit destinations
        if must_visit:
            for place_name in must_visit:
                dest = self.db.query(Destination).filter(
                    Destination.name.ilike(f"%{place_name}%")
                ).first()
                if dest and dest not in selected:
                    selected.append(dest)
        
        # Then, add destinations matching interests
        if interests and len(selected) < duration:
            for interest in interests:
                # Map interest to category
                category = self._map_interest_to_category(interest)
                if category:
                    dests = self.db.query(Destination).filter(
                        Destination.category == category
                    ).limit(2).all()
                    
                    for dest in dests:
                        if dest not in selected and len(selected) < duration:
                            selected.append(dest)
        
        # If still not enough, add popular destinations
        if len(selected) < duration:
            popular = self._get_popular_destinations(duration - len(selected))
            for dest in popular:
                if dest not in selected:
                    selected.append(dest)
        
        return selected[:duration]  # Limit to duration
    
    def _map_interest_to_category(self, interest: str) -> Optional[str]:
        """Map user interest to destination category."""
        interest_lower = interest.lower()
        
        mapping = {
            "beach": "beach",
            "beaches": "beach",
            "coastal": "beach",
            "culture": "cultural",
            "cultural": "cultural",
            "history": "historical",
            "historical": "historical",
            "temple": "cultural",
            "wildlife": "wildlife",
            "safari": "wildlife",
            "nature": "nature",
            "hiking": "nature",
            "adventure": "nature",
            "tea": "nature",
            "relaxation": "beach"
        }
        
        return mapping.get(interest_lower)
    
    def _get_popular_destinations(self, count: int) -> List[Destination]:
        """Get popular tourist destinations as fallback."""
        return self.db.query(Destination).limit(count).all()
    
    def _order_destinations_by_region(
        self,
        destinations: List[Destination],
        clustered: Dict[str, List[int]],
        start_location: str
    ) -> List[Destination]:
        """
        Order destinations by region to minimize travel jumps.
        
        ACADEMIC NOTE: Simple region-based ordering.
        Could be improved with TSP algorithm for optimal routing.
        """
        # Priority order for regions (typical Sri Lanka itinerary flow)
        region_order = [
            "colombo_west",
            "south_coast",
            "hill_country",
            "cultural_triangle",
            "east_coast",
            "north",
            "other"
        ]
        
        ordered = []
        dest_dict = {d.id: d for d in destinations}
        
        for region in region_order:
            if region in clustered:
                for dest_id in clustered[region]:
                    if dest_id in dest_dict:
                        ordered.append(dest_dict[dest_id])
        
        return ordered if ordered else destinations
    
    def _find_closest_destination_id(self, location_name: str) -> Optional[int]:
        """Find destination ID for a location name (e.g., 'Colombo')."""
        dest = self.db.query(Destination).filter(
            Destination.name.ilike(f"%{location_name}%")
        ).first()
        return dest.id if dest else 1  # Default to ID 1
    
    def _generate_day(
        self,
        day_num: int,
        destination: Destination,
        current_location: str,
        current_dest_id: int,
        daily_budget: float,
        accommodation_level: str,
        travel_style: str,
        transport_mode: str,
        group_size: int,
        routing_helper,
        is_last_day: bool
    ) -> Dict[str, Any]:
        """
        Generate single day itinerary with realistic routing.
        
        Returns day data with activities, transport, accommodation, meals.
        """
        day_data = {
            "day": day_num,
            "destinations": [],
            "activities": [],
            "transport": [],
            "accommodation": {},
            "meals": {},
            "daily_total": 0
        }
        
        if not destination:
            return day_data
        
        # Add destination
        day_data["destinations"].append({
            "name": destination.name,
            "description": destination.description,
            "category": destination.category,
            "duration_hours": destination.estimated_duration_hours or 4.0
        })
        
        # Calculate costs
        costs = self._calculate_daily_costs(
            destination,
            accommodation_level,
            travel_style,
            daily_budget,
            group_size,
            is_last_day
        )
        
        # Add activities
        day_data["activities"] = self._generate_activities(destination, travel_style)
        
        # Add transport (if not first day) using routing helper
        if day_num > 1:
            route = routing_helper.calculate_route(
                current_dest_id,
                destination.id,
                transport_mode
            )
            
            if route:
                day_data["transport"].append({
                    "from": current_location,
                    "to": destination.name,
                    "mode": route["mode"],
                    "cost": route["cost_per_person"],
                    "duration_minutes": route["duration_minutes"],
                    "distance_km": route.get("distance_km", 0)
                })
            else:
                # Fallback if route not found
                day_data["transport"].append({
                    "from": current_location,
                    "to": destination.name,
                    "mode": transport_mode,
                    "cost": costs["transport"],
                    "duration_minutes": 180
                })
        
        # Add accommodation (if not last day)
        if not is_last_day:
            day_data["accommodation"] = {
                "location": destination.district or destination.name,
                "level": accommodation_level,
                "cost": costs["accommodation"]
            }
        
        # Add meals
        day_data["meals"] = {
            "breakfast": costs["breakfast"],
            "lunch": costs["lunch"],
            "dinner": costs["dinner"]
        }
        
        # Calculate total
        day_data["daily_total"] = sum([
            costs["activities"],
            costs["transport"],
            costs["accommodation"],
            costs["breakfast"],
            costs["lunch"],
            costs["dinner"]
        ])
        
        return day_data
    
    def _calculate_daily_costs(
        self,
        destination: Destination,
        accommodation_level: str,
        travel_style: str,
        daily_budget: float,
        group_size: int,
        is_last_day: bool
    ) -> Dict[str, int]:
        """
        Calculate realistic daily costs with group size scaling.
        
        ACADEMIC NOTE: Uses Sri Lankan price ranges (Week 4 updated).
        Budget enforcement and group discounts applied here.
        """
        # Accommodation costs (per room/night in LKR) - can be shared
        accommodation_costs = {
            "budget": 3000,
            "midrange": 8000,
            "luxury": 20000
        }
        
        # Meal costs (per person per meal in LKR)
        meal_costs = {
            "budget": {"breakfast": 500, "lunch": 800, "dinner": 1000},
            "midrange": {"breakfast": 800, "lunch": 1500, "dinner": 2000},
            "luxury": {"breakfast": 1500, "lunch": 3000, "dinner": 4000}
        }
        
        level = accommodation_level or "midrange"
        
        # Activities cost
        activities_cost = destination.entrance_fee_foreign or 0
        activities_cost += destination.average_activity_cost or 1000
        
        # Transport cost (simplified)
        transport_cost = 2000 if travel_style == "adventurous" else 1500
        
        meals = meal_costs.get(level, meal_costs["midrange"])
        
        return {
            "activities": activities_cost,
            "transport": transport_cost,
            "accommodation": accommodation_costs.get(level, 8000) if not is_last_day else 0,
            "breakfast": meals["breakfast"],
            "lunch": meals["lunch"],
            "dinner": meals["dinner"]
        }
    
    def _generate_activities(self, destination: Destination, travel_style: str) -> List[Dict[str, Any]]:
        """Generate activity suggestions for destination."""
        activities = []
        
        # Base activity: visit the destination
        activities.append({
            "name": f"Visit {destination.name}",
            "description": destination.description or f"Explore {destination.name}",
            "duration_hours": destination.estimated_duration_hours or 3.0
        })
        
        # Add based on category
        if destination.category == "beach":
            activities.append({
                "name": "Beach activities",
                "description": "Swimming, snorkeling, or relaxing on the beach",
                "duration_hours": 2.0
            })
        elif destination.category == "wildlife":
            activities.append({
                "name": "Wildlife safari",
                "description": "Safari to spot wildlife",
                "duration_hours": 4.0
            })
        elif destination.category == "cultural" or destination.category == "historical":
            activities.append({
                "name": "Cultural exploration",
                "description": "Visit temples and historical sites",
                "duration_hours": 3.0
            })
        
        return activities
    
    def _generate_summary(self, days: List[Dict], total_cost: int, budget: int) -> Dict[str, Any]:
        """Generate itinerary summary statistics."""
        # Count unique destinations
        all_destinations = []
        for day in days:
            for dest in day.get("destinations", []):
                if dest["name"] not in all_destinations:
                    all_destinations.append(dest["name"])
        
        # Sum costs by category
        accommodation_total = sum(day.get("accommodation", {}).get("cost", 0) for day in days)
        transport_total = sum(
            sum(t.get("cost", 0) for t in day.get("transport", []))
            for day in days
        )
        meals_total = sum(
            day.get("meals", {}).get("breakfast", 0) +
            day.get("meals", {}).get("lunch", 0) +
            day.get("meals", {}).get("dinner", 0)
            for day in days
        )
        activities_total = total_cost - accommodation_total - transport_total - meals_total
        
        return {
            "total_destinations": len(all_destinations),
            "destinations": all_destinations,
            "accommodation_cost": accommodation_total,
            "transport_cost": transport_total,
            "meals_cost": meals_total,
            "activities_cost": max(0, activities_total),
            "total_cost": total_cost,
            "budget": budget,
            "remaining_budget": budget - total_cost,
            "within_budget": total_cost <= budget
        }
    
    def _generate_title(self, duration: int, interests: List[str], must_visit: List[str]) -> str:
        """Generate descriptive itinerary title."""
        if must_visit:
            return f"{duration}-Day {must_visit[0]} Adventure"
        elif interests:
            interest_str = interests[0].title()
            return f"{duration}-Day {interest_str} Tour of Sri Lanka"
        else:
            return f"{duration}-Day Highlights of Sri Lanka"
    
    def generate_natural_summary(self, itinerary: Dict[str, Any]) -> str:
        """
        Generate natural language summary using LLM.
        
        Args:
            itinerary: Complete itinerary dict
        
        Returns:
            Natural language summary
        """
        # Create prompt for LLM
        prompt = f"""Generate a friendly 2-3 sentence summary of this Sri Lanka travel itinerary:

Title: {itinerary['title']}
Duration: {itinerary['total_days']} days
Destinations: {', '.join(itinerary['summary']['destinations'])}
Total Cost: LKR {itinerary['total_cost']:,}
Budget: LKR {itinerary['budget']:,}

Write an enthusiastic, natural summary highlighting the key experiences."""

        if self.ai_client and settings.AI_PROVIDER == "openai":
            try:
                response = self.ai_client.chat.completions.create(
                    model=settings.OPENAI_MODEL,
                    messages=[
                        {"role": "system", "content": "You are a travel planning assistant."},
                        {"role": "user", "content": prompt}
                    ],
                    temperature=0.7,
                    max_tokens=150
                )
                return response.choices[0].message.content
            except:
                pass
        
        # Fallback to template
        return f"Your {itinerary['total_days']}-day adventure visiting {', '.join(itinerary['summary']['destinations'][:3])} with a total cost of LKR {itinerary['total_cost']:,}."
