from __future__ import annotations

from dataclasses import dataclass
from typing import Dict, List, Optional, Set, Tuple

from app.schemas.itinerary import BudgetViolationError, RoutingError

MAX_TRAVEL_HOURS_PER_DAY = 5.5
MIN_SURVIVAL_PER_DAY_PER_PERSON = 1500.0


@dataclass
class TransportLeg:
    from_id: int
    to_id: int
    transport_type: str
    duration_hours: float
    cost_lkr: float


class ItineraryCPS:
    """
    Constraint Satisfaction Problem solver for multi-day Sri Lanka itinerary planning.

    Variables  : D_1, D_2, ..., D_N  —  destination assigned to each travel day.
    Domains    : D_1 = {start_id}  |  D_N = {end_id}  |  D_i ⊆ allowed_ids
    Constraints:
        C1 (Sequence) : a transport edge must exist between consecutive day assignments.
        C2 (Time)     : every inter-destination leg must be ≤ MAX_TRAVEL_HOURS_PER_DAY.
        C3 (Budget)   : cumulative hotel + transport costs ≤ fixed_budget_ceiling.

    Algorithm : chronological backtracking.
    Heuristic : candidates ordered by user-interest score (most-promising-first).
    Self-loops : included so the solver can keep a traveller at the same destination
                 for multiple consecutive days when the route or budget requires it.
    """

    def __init__(
        self,
        days: int,
        budget_lkr: float,
        group_size: int,
        start_id: int,
        end_id: int,
        allowed_ids: Set[int],
        edges: Dict[int, List[Tuple[int, str, float, float]]],
        hotel_costs: Dict[int, float],
        interest_scores: Dict[int, int],
        already_at_start: bool = False,
    ) -> None:
        self.days = days
        self.group_size = group_size
        self.start_id = start_id
        self.end_id = end_id
        self.allowed_ids = allowed_ids
        self.hotel_costs = hotel_costs
        self.interest_scores = interest_scores
        self.already_at_start = already_at_start
        # For round trips the traveller arrives home on the last day — no hotel needed.
        self.is_round_trip = (start_id == end_id)

        # Add self-loop (stay) edges so consecutive days can map to the same
        # destination without needing a transport hop.
        self.edges: Dict[int, List[Tuple[int, str, float, float]]] = {}
        for dest_id in allowed_ids:
            dest_edges = list(edges.get(dest_id, []))
            if not any(to == dest_id for to, *_ in dest_edges):
                dest_edges.append((dest_id, "stay", 0.0, 0.0))
            self.edges[dest_id] = dest_edges

        # C3 ceiling: only hotels + transport costs compete for this slice.
        # The rest is guaranteed for food and activities.
        survival_reserve = MIN_SURVIVAL_PER_DAY_PER_PERSON * days * group_size
        self.fixed_budget_ceiling = budget_lkr - survival_reserve

    # ── Helpers ───────────────────────────────────────────────────────────────

    def _hotel_cost(self, dest_id: int) -> float:
        return self.hotel_costs.get(dest_id, 5000.0)

    def _neighbors(
        self, from_id: int, visited: set[int]
    ) -> List[Tuple[int, str, float, float]]:
        """
        Edges from from_id satisfying C1 and C2, ordered by interest score.
        Already-visited destinations and self-loops are pushed to the back so
        the solver explores new places before backtracking to revisits.
        """
        candidates = [
            (to_id, mode, hours, cost)
            for to_id, mode, hours, cost in self.edges.get(from_id, [])
            if to_id in self.allowed_ids and hours <= MAX_TRAVEL_HOURS_PER_DAY
        ]

        def _score(c: tuple) -> tuple:
            to_id = c[0]
            if to_id == from_id:          # self-loop: lowest priority
                return (0, -2, 0)
            if to_id in visited:          # revisit: second-lowest
                return (0, -1, self.interest_scores.get(to_id, 0))
            return (1, self.interest_scores.get(to_id, 0), 0)  # new place: highest

        candidates.sort(key=_score, reverse=True)
        return candidates

    # ── Public API ────────────────────────────────────────────────────────────

    def solve(self) -> Tuple[List[int], List[TransportLeg]]:
        """
        Returns (dest_id_sequence, transport_legs).
        dest_id_sequence has exactly `days` entries.
        transport_legs has one entry per inter-destination move (stays are omitted).

        Raises BudgetViolationError or RoutingError when no valid assignment exists.
        """
        if self.fixed_budget_ceiling <= 0:
            raise BudgetViolationError(
                "Budget is too low to cover even basic survival costs for this trip duration."
            )

        # Day 1 hotel is free when the user is already physically at the start.
        day1_hotel_cost = 0.0 if self.already_at_start else self._hotel_cost(self.start_id)

        # Single-day trip: stay at start regardless of end_id.
        if self.days == 1:
            if day1_hotel_cost > self.fixed_budget_ceiling:
                raise BudgetViolationError(
                    f"Accommodation at the starting destination costs {day1_hotel_cost:,.0f} LKR, "
                    "which exceeds the available fixed budget."
                )
            return [self.start_id], []

        assignment: List[int] = [self.start_id]
        legs: List[TransportLeg] = []

        if self._backtrack(assignment, legs, day1_hotel_cost):
            return assignment, legs

        raise RoutingError(
            f"No valid {self.days}-day route found between the requested destinations "
            "within the given budget and travel-time constraints. "
            "Try increasing your budget, reducing the number of days, or choosing closer destinations. "
            "For flexible travel between any two points in Sri Lanka, use PickMe (app: pickme.lk) "
            "or Uber as a private transfer option."
        )

    # ── Backtracking ──────────────────────────────────────────────────────────

    def _backtrack(
        self,
        assignment: List[int],
        legs: List[TransportLeg],
        cumulative_fixed: float,
    ) -> bool:
        current_day = len(assignment)  # number of days assigned so far

        # Base case: all days assigned — valid only if we ended at end_id.
        if current_day == self.days:
            return assignment[-1] == self.end_id

        current_id = assignment[-1]
        steps_left = self.days - current_day  # hops still to assign
        is_final_hop = steps_left == 1
        visited = set(assignment)

        for to_id, mode, hours, leg_cost in self._neighbors(current_id, visited):
            # C1/C2 already enforced by _neighbors.

            # On the final hop we must land exactly on end_id.
            if is_final_hop and to_id != self.end_id:
                continue

            # Round-trip final day: traveller arrives home, no hotel needed.
            hotel_cost = 0.0 if (is_final_hop and self.is_round_trip) else self._hotel_cost(to_id)
            new_cumulative = cumulative_fixed + leg_cost + hotel_cost

            # C3: hard budget constraint — prune this branch.
            if new_cumulative > self.fixed_budget_ceiling:
                continue

            assignment.append(to_id)
            legs.append(
                TransportLeg(
                    from_id=current_id,
                    to_id=to_id,
                    transport_type=mode,
                    duration_hours=hours,
                    cost_lkr=leg_cost,
                )
            )

            if self._backtrack(assignment, legs, new_cumulative):
                return True

            assignment.pop()
            legs.pop()

        return False
