from sqlalchemy import Column, Integer, String, Date, ForeignKey
from sqlalchemy.orm import relationship
from app.core.db import Base


class Event(Base):
    __tablename__ = "events"

    id = Column(Integer, primary_key=True, index=True)
    destination_id = Column(Integer, ForeignKey("destinations.id"), nullable=True)

    name = Column(String(200), nullable=False)
    event_type = Column(String(80), nullable=True)

    start_date = Column(Date, nullable=True)
    end_date = Column(Date, nullable=True)

    expected_crowd_level = Column(Integer, nullable=True)
    notes = Column(String(500), nullable=True)

    destination = relationship("Destination", backref="events")