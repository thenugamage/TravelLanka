from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from starlette.middleware.sessions import SessionMiddleware

from app.core.config import SECRET_KEY
from app.core.db import Base, engine, SessionLocal
from app.routers.destinations import router as destinations_router
from app.routers.itinerary import router as itinerary_router
from app.routers.transport_edges import router as transport_edges_router
from app.routers.chat import router as chat_router
from app.routers.auth import router as auth_router
from app.routers.dayout import router as dayout_router
from app.admin_panel.router import router as admin_router

# Import models for table registration
from app.models.destination import Destination  # noqa: F401
from app.models.transport_edge import TransportEdge  # noqa: F401
from app.models.itinerary_plan import ItineraryPlan  # noqa: F401
from app.models.hotel import Hotel  # noqa: F401
from app.models.attraction import Attraction  # noqa: F401
from app.models.user import User  # noqa: F401
from app.models.event import Event  # noqa: F401
from app.models.climate_monthly import ClimateMonthly  # noqa: F401


from app.seed.seed_data import seed_destinations, seed_transport, seed_hotels, seed_events, seed_climate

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
app.include_router(auth_router, prefix="/auth", tags=["auth"])
app.include_router(admin_router)


@app.on_event("startup")
def startup():
    Base.metadata.create_all(bind=engine)

    db = SessionLocal()
    try:
        seed_destinations(db)
        seed_transport(db)
        seed_hotels(db)
        seed_events(db)
        seed_climate(db)
    finally:
        db.close()


@app.get("/health")
def health():
    return {"status": "ok"}