from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.core.db import Base, engine, SessionLocal
from app.routers.destinations import router as destinations_router

# IMPORTANT: import models so SQLAlchemy knows all tables
from app.models.destination import Destination  # noqa: F401
from app.models.transport_edge import TransportEdge  # noqa: F401

from app.seed.seed_data import seed_destinations, seed_transport

from app.routers.itinerary import router as itinerary_router

from app.core.db import Base, engine, SessionLocal   # ✅ FIXED
import app.models  # important for table registration

app = FastAPI(title="TravelLanka API", version="0.3.0")

app.include_router(itinerary_router)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

@app.on_event("startup")
def startup():
    # Create tables
    Base.metadata.create_all(bind=engine)

    # Seed data
    db = SessionLocal()
    try:
        seed_destinations(db)
        seed_transport(db)
    finally:
        db.close()

app.include_router(destinations_router)

@app.get("/health")
def health():
    return {"status": "ok", "service": "travellanka-api"}