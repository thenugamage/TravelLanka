from typing import List, Dict, Any
from app.models.attraction import Attraction
from app.models.transport_edge import TransportEdge


class CSPSolver:
    def __init__(self, budget: float, days: int):
        self.budget = budget
        self.days = days
        self.total_cost = 0
        self.solution = []

    def budget_valid(self, cost: float) -> bool:
        return (self.total_cost + cost) <= self.budget

    def add_activity(self, attraction: Attraction):
        if not self.budget_valid(attraction.average_cost):
            return False

        self.total_cost += attraction.average_cost
        self.solution.append(attraction)
        return True

    def solve(self, attractions: List[Attraction]) -> Dict[str, Any]:
        daily_limit = len(attractions) // self.days if self.days > 0 else 0
        count = 0

        for attraction in attractions:
            if count >= daily_limit * self.days:
                break

            if self.add_activity(attraction):
                count += 1

        return {
            "total_cost": self.total_cost,
            "activities_selected": len(self.solution),
            "itinerary": self.solution
        }