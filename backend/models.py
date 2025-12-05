from sqlalchemy import Column, Integer, String, Float
from database import Base


class Place(Base):
    """
    A place/attraction that can appear in an itinerary.
    Later we can filter by city, category, etc.
    """
    __tablename__ = "places"

    id = Column(Integer, primary_key=True, index=True)
    name = Column(String, nullable=False)           # e.g. "Galle Face Green"
    city = Column(String, nullable=False, index=True)   # e.g. "Colombo"
    category = Column(String, nullable=False)       # e.g. "beach", "culture"
    description = Column(String, nullable=True)
    avg_cost_usd = Column(Float, nullable=True)
    latitude = Column(Float, nullable=True)
    longitude = Column(Float, nullable=True)
