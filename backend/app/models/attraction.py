from sqlalchemy import Column, Integer, String, Float, ForeignKey
from sqlalchemy.orm import relationship
from app.core.db import Base


class Attraction(Base):
    __tablename__ = "attractions"

    id = Column(Integer, primary_key=True, index=True)
    destination_id = Column(Integer, ForeignKey("destinations.id"), nullable=False)

    name = Column(String(200), nullable=False)
    category = Column(String(80), nullable=True)

    lat = Column(Float, nullable=True)
    lng = Column(Float, nullable=True)

    avg_visit_minutes = Column(Integer, nullable=True)
    entry_fee_lkr = Column(Float, nullable=True)

    rating = Column(Float, nullable=True)
    popularity = Column(Float, nullable=True)

    destination = relationship("Destination", backref="attractions")