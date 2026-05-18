from typing import Optional
from fastapi import APIRouter, Depends, Query
from sqlalchemy.orm import Session
from sqlalchemy import func

from app.core.db import get_db
from app.models.bus_schedule import BusSchedule

router = APIRouter(prefix="/bus-schedules", tags=["bus-schedules"])

# City name aliases — normalises common variants before DB lookup
_ALIASES: dict[str, str] = {
    "mahanuwara": "Kandy",
    "nuwara eliya": "NuwaraEliya",
    "nuwaraeliya": "NuwaraEliya",
    "nuwara-eliya": "NuwaraEliya",
    "trinco": "Trincomalee",
    "jaffna": "Jaffna",
    "anuradhapura": "Anuradhapura",
    "anuradapura": "Anuradhapura",
    "batticaloa": "Batticaloa",
    "batticalao": "Batticaloa",
    "vavuniya": "Vavuniya",
    "vauniya": "Vavuniya",
    "matara": "Matara",
    "galle": "Galle",
    "colombo": "Colombo",
    "kandy": "Kandy",
    "badulla": "Badulla",
    "ella": "Badulla",           # Ella buses go to/from Badulla
    "hambantota": "Hambantota",
    "tangalle": "Tangalle",
    "negombo": "Negombo",
    "kurunegala": "Kurunegala",
    "ratnapura": "Ratnapura",
    "ampara": "Ampara",
    "mahiyanganaya": "Mahiyanganaya",
    "ambalangoda": "Ambalangoda",
    "panadura": "Panadura",
    "kaduwela": "Kaduwela",
    "kegalle": "Kegalle",
    "matale": "Matale",
    "dambulla": "Dambulla",
    "sigiriya": "Dambulla",     # Sigiriya buses go via Dambulla
}


def _normalise(city: str) -> str:
    return _ALIASES.get(city.lower().strip(), city.strip())


@router.get("")
def get_bus_schedules(
    from_city: str = Query(..., description="Origin city name"),
    to_city: str = Query(..., description="Destination city name"),
    db: Session = Depends(get_db),
):
    fc = _normalise(from_city)
    tc = _normalise(to_city)

    rows = (
        db.query(BusSchedule)
        .filter(
            func.lower(BusSchedule.from_city) == fc.lower(),
            func.lower(BusSchedule.to_city) == tc.lower(),
        )
        .order_by(BusSchedule.departure_time)
        .all()
    )

    # If no direct match, try reversed (user may have from/to swapped)
    reversed_available = False
    if not rows:
        reversed_rows = (
            db.query(BusSchedule)
            .filter(
                func.lower(BusSchedule.from_city) == tc.lower(),
                func.lower(BusSchedule.to_city) == fc.lower(),
            )
            .limit(1)
            .all()
        )
        reversed_available = bool(reversed_rows)

    return {
        "from_city": fc,
        "to_city": tc,
        "count": len(rows),
        "reversed_available": reversed_available,
        "schedules": [
            {
                "id": r.id,
                "route_no": r.route_no,
                "route_name": r.route_name,
                "departure_time": r.departure_time,
                "arrival_time": r.arrival_time,
                "duration_hours": r.duration_hours,
                "service_class": r.service_class,
                "operator": r.operator,
                "via_stops": r.via_stops,
                "day_type": r.day_type,
            }
            for r in rows
        ],
    }
