from fastapi import FastAPI
from pydantic import BaseModel
from typing import List, Optional, Literal

from database import Base, engine
from models import Place  # make sure this import is used so SQLAlchemy knows about Place



# Create the FastAPI application object
app = FastAPI()

# Create the tables in the database (if they don't already exist)
Base.metadata.create_all(bind=engine)

class TripPreferences(BaseModel):
    """What the user sends to request an itinerary."""
    start_location: str           # e.g. "Colombo"
    number_of_days: int           # e.g. 5
    budget_level: Literal["low", "medium", "high"]
    interests: List[str]          # e.g. ["beach", "culture"]
    travel_month: Optional[str] = None  # e.g. "December"


class ItineraryDay(BaseModel):
    """Plan for a single day."""
    day_number: int               # Day 1, Day 2, ...
    title: str                    # e.g. "Colombo city tour"
    activities: List[str]         # List of activities for that day
    estimated_cost_usd: float     # Rough cost for the day


class ItineraryResponse(BaseModel):
    """What the API returns to the app."""
    trip_name: str
    total_days: int
    currency: str
    days: List[ItineraryDay]


def generate_itinerary_ai(prefs: TripPreferences) -> ItineraryResponse:
    """
    For now: very simple dummy itinerary generator.
    Later we'll replace the inside of this function
    with real AI + database logic.
    """

    # Decide a base daily cost from budget level
    if prefs.budget_level == "low":
        daily_cost = 50.0
    elif prefs.budget_level == "medium":
        daily_cost = 100.0
    else:
        daily_cost = 200.0

    # Build fake days
    days: List[ItineraryDay] = []
    for day_index in range(1, prefs.number_of_days + 1):
        day = ItineraryDay(
            day_number=day_index,
            title=f"Day {day_index} in {prefs.start_location}",
            activities=[
                f"Explore {prefs.start_location}",
                f"Activity based on interests: {', '.join(prefs.interests) or 'general sightseeing'}",
            ],
            estimated_cost_usd=daily_cost,
        )
        days.append(day)

    response = ItineraryResponse(
        trip_name=f"{prefs.number_of_days}-day trip from {prefs.start_location}",
        total_days=prefs.number_of_days,
        currency="USD",
        days=days,
    )
    return response



@app.post("/itinerary", response_model=ItineraryResponse)
def itinerary_endpoint(prefs: TripPreferences):
    """
    API endpoint: takes trip preferences from the client
    and delegates the actual planning to generate_itinerary_ai.
    """
    return generate_itinerary_ai(prefs)

