from __future__ import annotations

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
