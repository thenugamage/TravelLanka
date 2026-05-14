from __future__ import annotations

import difflib
import logging
import math
from typing import Dict, List, Optional

from sqlalchemy.orm import Session

from app.models.destination import Destination
from app.schemas.dayout import DayOutPlan, DayOutProfile, DayOutTimeSlot
from app.services.weather_service import get_weather, is_outdoor_friendly

logger = logging.getLogger(__name__)


def _haversine(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    R = 6371.0
    if not all([lat1, lon1, lat2, lon2]):
        return 999.0
    phi1, phi2 = math.radians(lat1), math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlambda = math.radians(lon2 - lon1)
    a = (
        math.sin(dphi / 2.0) ** 2
        + math.cos(phi1) * math.cos(phi2) * math.sin(dlambda / 2.0) ** 2
    )
    return R * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a))


def _fuzzy_find_dest(db: Session, name: str) -> Optional[Destination]:
    d = db.query(Destination).filter(Destination.name.ilike(f"%{name}%")).first()
    if d:
        return d
    all_dests = db.query(Destination).all()
    matches = difflib.get_close_matches(
        name, [dest.name for dest in all_dests], n=1, cutoff=0.6
    )
    if matches:
        for dest in all_dests:
            if dest.name == matches[0]:
                return dest
    return None


def _find_by_interests(
    db: Session,
    interests: List[str],
    start_dest: Optional[Destination],
    limit: int = 5,
) -> List[Destination]:
    all_dests = db.query(Destination).all()
    scored = []
    for d in all_dests:
        tags = (d.tags or "").lower()
        score = sum(1 for i in interests if i.lower() in tags)
        dist = 999.0
        if start_dest and d.lat and d.lng and start_dest.lat and start_dest.lng:
            dist = _haversine(start_dest.lat, start_dest.lng, d.lat, d.lng)
        if score > 0:
            scored.append((score, dist, d))
    scored.sort(key=lambda x: (-x[0], x[1]))
    return [x[2] for x in scored[:limit]]


def generate_dayout_plan(db: Session, profile: DayOutProfile) -> Optional[DayOutPlan]:
    """
    Build a complete DayOutPlan from a finished survey profile.
    DB provides coordinates and tag context; Gemini generates the actual plan.
    """
    from app.services.llm_prompt_parser import generate_dayout_plan_text

    start_dest = (
        _fuzzy_find_dest(db, profile.start_location)
        if profile.start_location
        else None
    )

    dest_context: Dict = {}

    if profile.has_destination and profile.destination:
        target = _fuzzy_find_dest(db, profile.destination)
        if target:
            dest_context = {
                "name": target.name,
                "lat": target.lat,
                "lng": target.lng,
                "tags": target.tags or "",
                "region": target.region or "Sri Lanka",
                "description": target.description or "",
                "alternatives": [],
            }
        else:
            dest_context = {
                "name": profile.destination,
                "lat": None,
                "lng": None,
                "tags": "",
                "region": "Sri Lanka",
                "description": "",
                "alternatives": [],
            }
    else:
        candidates = _find_by_interests(db, profile.interests, start_dest, limit=5)
        if candidates:
            top = candidates[0]
            dest_context = {
                "name": top.name,
                "lat": top.lat,
                "lng": top.lng,
                "tags": top.tags or "",
                "region": top.region or "Sri Lanka",
                "description": top.description or "",
                "alternatives": [c.name for c in candidates[1:4]],
            }
        else:
            dest_context = {
                "name": "",
                "lat": None,
                "lng": None,
                "tags": "",
                "region": "Sri Lanka",
                "description": "",
                "alternatives": [],
            }

    # ── Live weather check ────────────────────────────────────────────────────
    lat = dest_context.get("lat")
    lng = dest_context.get("lng")
    weather_dict: Optional[dict] = None
    weather_warning: Optional[str] = None

    if lat and lng:
        weather_dict = get_weather(float(lat), float(lng))
        if weather_dict and not is_outdoor_friendly(weather_dict):
            condition = weather_dict.get("condition", "adverse weather")
            dest_name = dest_context.get("name", "your destination")
            weather_warning = (
                f"⚠️ Weather alert: {condition} expected in {dest_name}. "
                "Indoor venues and covered activities have been prioritised in your plan."
            )

    plan_dict = generate_dayout_plan_text(profile.model_dump(), dest_context, weather=weather_dict)
    if not plan_dict:
        logger.warning("Gemini returned no day-out plan")
        return None

    try:
        schedule = [
            DayOutTimeSlot(
                time=s.get("time", ""),
                activity=s.get("activity", ""),
                location=s.get("location"),
                duration=s.get("duration", ""),
                cost_lkr=float(s["cost_lkr"]) if s.get("cost_lkr") is not None else None,
                notes=s.get("notes"),
            )
            for s in (plan_dict.get("schedule") or [])
            if isinstance(s, dict)
        ]

        final_name = plan_dict.get("destination") or dest_context.get("name", "")
        lat = dest_context.get("lat")
        lng = dest_context.get("lng")
        if not lat:
            enriched = _fuzzy_find_dest(db, final_name)
            if enriched:
                lat, lng = enriched.lat, enriched.lng

        return DayOutPlan(
            destination=final_name,
            destination_lat=lat,
            destination_lng=lng,
            tagline=plan_dict.get("tagline", ""),
            travel_info=plan_dict.get("travel_info", ""),
            travel_duration_str=plan_dict.get("travel_duration_str", ""),
            travel_cost_per_person_lkr=float(plan_dict.get("travel_cost_per_person_lkr") or 0),
            schedule=schedule,
            food_spots=plan_dict.get("food_spots") or [],
            highlights=plan_dict.get("highlights") or [],
            tips=plan_dict.get("tips") or [],
            entry_fees_per_person_lkr=float(plan_dict.get("entry_fees_per_person_lkr") or 0),
            food_budget_per_person_lkr=float(plan_dict.get("food_budget_per_person_lkr") or 0),
            total_per_person_lkr=float(plan_dict.get("total_per_person_lkr") or 0),
            best_for=plan_dict.get("best_for", ""),
            weather_note=plan_dict.get("weather_note"),
            weather_warning=weather_warning,
        )
    except Exception as e:
        logger.error("Failed to build DayOutPlan: %s", e, exc_info=True)
        return None
