from __future__ import annotations

import math
from collections import defaultdict, deque
from typing import Dict, List, Set, Tuple

from sqlalchemy import text
from sqlalchemy.orm import Session


# adjacency[from_id] = list of (to_id, transport_type, duration_hours, cost_lkr)
Adj = Dict[int, List[Tuple[int, str, float, float]]]


def load_transport_graph(db: Session, allowed_ids: Set[int]) -> Adj:
    rows = db.execute(
        text(
            """
            SELECT from_destination_id, to_destination_id, transport_type, duration_hours, cost_lkr
            FROM transport_edges
            WHERE from_destination_id = ANY(:ids) AND to_destination_id = ANY(:ids)
            ORDER BY from_destination_id, cost_lkr ASC
            """
        ),
        {"ids": list(allowed_ids)},
    ).fetchall()

    adj: Adj = defaultdict(list)
    for f, t, mode, hours, cost in rows:
        adj[int(f)].append((int(t), str(mode), float(hours), float(cost)))
    return adj


def is_reachable(adj: Adj, start_id: int, target_id: int) -> bool:
    if start_id == target_id:
        return True
    q = deque([start_id])
    seen = {start_id}
    while q:
        cur = q.popleft()
        for nxt, *_ in adj.get(cur, []):
            if nxt == target_id:
                return True
            if nxt not in seen:
                seen.add(nxt)
                q.append(nxt)
    return False


def _haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    R = 6371.0
    phi1, phi2 = math.radians(lat1), math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlambda = math.radians(lon2 - lon1)
    a = math.sin(dphi / 2) ** 2 + math.cos(phi1) * math.cos(phi2) * math.sin(dlambda / 2) ** 2
    return R * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def complete_transport_graph(
    adj: Adj,
    dest_coords: Dict[int, Tuple[float, float]],
    max_hours: float = 5.5,
    avg_speed_kmh: float = 45.0,
    road_factor: float = 1.3,
    boarding_buffer_h: float = 0.5,
    bus_rate_per_km: float = 12.0,
    min_bus_cost_lkr: float = 150.0,
) -> Adj:
    """
    Adds virtual 'bus' edges for destination pairs that have no DB edge and whose
    estimated road travel time (haversine × road factor / speed + buffer) is ≤ max_hours.
    Existing DB edges are never overwritten — they always take priority.
    """
    existing: Set[Tuple[int, int]] = set()
    for from_id, neighbors in adj.items():
        for to_id, *_ in neighbors:
            existing.add((from_id, to_id))

    new_adj: Adj = defaultdict(list)
    for from_id, neighbors in adj.items():
        new_adj[from_id].extend(neighbors)

    ids = list(dest_coords.keys())
    for i, a_id in enumerate(ids):
        a_lat, a_lng = dest_coords[a_id]
        for b_id in ids[i + 1:]:
            b_lat, b_lng = dest_coords[b_id]
            if not (a_lat and a_lng and b_lat and b_lng):
                continue

            dist_km = _haversine_km(a_lat, a_lng, b_lat, b_lng)
            duration_h = round((dist_km * road_factor / avg_speed_kmh) + boarding_buffer_h, 1)

            if duration_h > max_hours:
                continue

            cost = float(round(max(dist_km * bus_rate_per_km, min_bus_cost_lkr)))

            if (a_id, b_id) not in existing:
                new_adj[a_id].append((b_id, "bus", duration_h, cost))
            if (b_id, a_id) not in existing:
                new_adj[b_id].append((a_id, "bus", duration_h, cost))

    return dict(new_adj)
