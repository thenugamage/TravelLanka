from typing import Optional
from sqlalchemy import Integer, String, Float, ForeignKey, Text, Boolean
from sqlalchemy.orm import Mapped, mapped_column, relationship
from app.core.db import Base


class Attraction(Base):
    __tablename__ = "attractions"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)

    # Foreign key to destination
    destination_id: Mapped[int] = mapped_column(
        Integer, ForeignKey("destinations.id"), nullable=False, index=True
    )

    # Google Places identity
    google_place_id: Mapped[Optional[str]] = mapped_column(String(200), nullable=True, unique=True)

    # Core info
    name: Mapped[str] = mapped_column(String(300), nullable=False)
    category: Mapped[Optional[str]] = mapped_column(String(100), nullable=True)  # e.g. "culture,hiking"
    description: Mapped[Optional[str]] = mapped_column(Text, nullable=True)

    # Location
    lat: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    lng: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    address: Mapped[Optional[str]] = mapped_column(String(400), nullable=True)

    # Ratings
    rating: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    user_ratings_total: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)

    # Visit details
    avg_visit_minutes: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)
    entry_fee_lkr: Mapped[Optional[float]] = mapped_column(Float, nullable=True)

    # Media
    photo_url: Mapped[Optional[str]] = mapped_column(Text, nullable=True)  # S3 URL or Google photo

    # Opening info from Google Places
    open_now: Mapped[Optional[bool]] = mapped_column(Boolean, nullable=True)
    opening_hours_text: Mapped[Optional[str]] = mapped_column(Text, nullable=True)  # JSON string of weekday_text

    # Operational status
    business_status: Mapped[Optional[str]] = mapped_column(String(50), nullable=True)

    # Popularity score (0.0 - 1.0), can be derived from user_ratings_total
    popularity: Mapped[Optional[float]] = mapped_column(Float, nullable=True)

    # Contact / web
    website: Mapped[Optional[str]] = mapped_column(Text, nullable=True)

    # Relationship
    destination = relationship("Destination", backref="attraction_list")