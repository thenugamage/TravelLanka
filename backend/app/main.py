import logging
import threading

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from starlette.middleware.sessions import SessionMiddleware

from app.core.config import GOOGLE_MAP_BACKEND_KEY, SECRET_KEY
from app.core.db import Base, engine, SessionLocal
from app.routers.destinations import router as destinations_router
from app.routers.itinerary import router as itinerary_router
from app.routers.transport_edges import router as transport_edges_router
from app.routers.chat import router as chat_router
from app.routers.auth import router as auth_router
from app.routers.dayout import router as dayout_router
from app.routers.places import router as places_router
from app.routers.laptop_location import router as laptop_location_router
from app.admin_panel.router import router as admin_router
from app.routers.poi import router as poi_router
from app.routers.news import router as news_router
from app.routers.fuel_prices import router as fuel_prices_router
from app.routers.emergency import router as emergency_router
from app.routers.bus_schedules import router as bus_schedules_router

# Import models for table registration
from app.models.destination import Destination  # noqa: F401
from app.models.transport_edge import TransportEdge  # noqa: F401
from app.models.itinerary_plan import ItineraryPlan  # noqa: F401
from app.models.hotel import Hotel  # noqa: F401
from app.models.attraction import Attraction  # noqa: F401
from app.models.user import User  # noqa: F401
from app.models.event import Event  # noqa: F401
from app.models.climate_monthly import ClimateMonthly  # noqa: F401
from app.models.place import Place  # noqa: F401
from app.models.active_trip_session import ActiveTripSession  # noqa: F401
from app.models.active_dayout_session import ActiveDayOutSession  # noqa: F401
from app.models.bus_schedule import BusSchedule  # noqa: F401

from app.seed.seed_data import seed_destinations, seed_transport, seed_hotels, seed_events, seed_climate
from app.seed.seed_bus_schedules import seed_bus_schedules

logger = logging.getLogger(__name__)

app = FastAPI(title="TravelLanka API", version="0.5.0")

app.add_middleware(SessionMiddleware, secret_key=SECRET_KEY)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(destinations_router)
app.include_router(itinerary_router)
app.include_router(transport_edges_router)
app.include_router(chat_router)
app.include_router(dayout_router)
app.include_router(places_router)
app.include_router(laptop_location_router)
app.include_router(auth_router, prefix="/auth", tags=["auth"])
app.include_router(admin_router)
app.include_router(poi_router)
app.include_router(news_router)
app.include_router(fuel_prices_router)
app.include_router(emergency_router)
app.include_router(bus_schedules_router)


def _run_enrichment() -> None:
    """Background thread: enrich rows that are missing photo/place data.

    Only touches rows where photo_url or google_place_id is NULL, so every
    restart after the first is effectively a no-op (all rows already filled).
    """
    db = SessionLocal()
    try:
        from app.services.places_service import enrich_all_places
        result = enrich_all_places(db)
        logger.info("Auto-enrichment complete: %s", result)
    except Exception:
        logger.warning("Auto-enrichment failed", exc_info=True)
    finally:
        db.close()


def _run_seed(name: str, fn, *args):
    """Run one seed function in its own session. Logs success/failure independently."""
    db = SessionLocal()
    try:
        fn(db, *args)
        logger.info("Seed OK: %s", name)
    except Exception:
        db.rollback()
        logger.exception("Seed FAILED: %s — check constraints or data", name)
    finally:
        db.close()


@app.on_event("startup")
def startup():
    Base.metadata.create_all(bind=engine)

    _run_seed("destinations",  seed_destinations)
    _run_seed("transport",     seed_transport)
    _run_seed("hotels",        seed_hotels)
    _run_seed("events",        seed_events)
    _run_seed("climate",       seed_climate)
    _run_seed("bus_schedules", seed_bus_schedules)

    # Populate photo_url / google_place_id for any rows added since last run.
    # Runs in a daemon thread so the server is immediately available on startup.
    # Guard: skip if the API key is absent (e.g. local dev without Maps key).
    if GOOGLE_MAP_BACKEND_KEY:
        threading.Thread(
            target=_run_enrichment, name="auto-enrichment", daemon=True
        ).start()
    else:
        logger.warning(
            "GOOGLE_MAP_BACKEND_KEY not configured — skipping auto-enrichment. "
            "Photo fields will remain null until the key is set and the server restarted."
        )


@app.get("/health")
def health():
    return {"status": "ok"}