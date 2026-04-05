from typing import Optional
from sqlalchemy import Integer, String, Float, ForeignKey, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship
from app.core.db import Base


class Hotel(Base):
    __tablename__ = "hotels"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)

    # Foreign key to destination
    destination_id: Mapped[int] = mapped_column(
        Integer, ForeignKey("destinations.id"), nullable=False, index=True
    )

    # Google Places identity
    google_place_id: Mapped[Optional[str]] = mapped_column(String(200), nullable=True, unique=True)

    # Core info
    name: Mapped[str] = mapped_column(String(300), nullable=False)
    address: Mapped[Optional[str]] = mapped_column(String(400), nullable=True)

    # Ratings & pricing
    rating: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    user_ratings_total: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)

    # price_level: 0=free, 1=inexpensive, 2=moderate, 3=expensive, 4=very expensive
    price_level: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)

    # Estimated price per night in LKR (derived from price_level or manually set)
    price_per_night_lkr: Mapped[Optional[float]] = mapped_column(Float, nullable=True)

    # Media
    photo_url: Mapped[Optional[str]] = mapped_column(Text, nullable=True)   # S3 URL or Google photo

    # Operational status from Google
    business_status: Mapped[Optional[str]] = mapped_column(String(50), nullable=True)

    # Contact / web
    website: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    phone: Mapped[Optional[str]] = mapped_column(String(50), nullable=True)

    # Geo coordinates
    lat: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    lng: Mapped[Optional[float]] = mapped_column(Float, nullable=True)

    # Relationship
    destination = relationship("Destination", backref="hotels")
