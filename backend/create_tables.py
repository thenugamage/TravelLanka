import os
from dotenv import load_dotenv

load_dotenv(os.path.join(os.path.dirname(__file__), "..", ".env"))

from app.core.db import engine, Base

# Import all models to ensure they are registered with Base.metadata
from app.models.destination import Destination
from app.models.transport_edge import TransportEdge
from app.models.itinerary_plan import ItineraryPlan
from app.models.hotel import Hotel
from app.models.attraction import Attraction
from app.models.event import Event
from app.models.climate_monthly import ClimateMonthly
from app.models.reviews_agg import ReviewsAgg
from app.models.raw_import import RawImport

print("Creating all tables...")
Base.metadata.create_all(bind=engine)
print("Finished creating tables.")
