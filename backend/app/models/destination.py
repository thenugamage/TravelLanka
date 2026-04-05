from typing import Optional
from sqlalchemy import String, Integer, Float, Text
from sqlalchemy.orm import Mapped, mapped_column
from app.core.db import Base


class Destination(Base):
    __tablename__ = "destinations"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    name: Mapped[str] = mapped_column(String(100), unique=True, index=True)
    region: Mapped[str] = mapped_column(String(50))              # e.g., Central, South, Western
    lat: Mapped[float] = mapped_column(Float)
    lng: Mapped[float] = mapped_column(Float)
    tags: Mapped[str] = mapped_column(String(200))               # comma-separated: culture,beach,nature

    # ── Google Places enrichment ──────────────────────────────────────────────
    google_place_id: Mapped[Optional[str]] = mapped_column(String(200), nullable=True)

    # Short editorial overview from Google (or manually written)
    description: Mapped[Optional[str]] = mapped_column(Text, nullable=True)

    # Aggregate rating from Google Places
    rating: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    user_ratings_total: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)

    # Hero image stored in S3 (or Google photo proxy URL as fallback)
    photo_url: Mapped[Optional[str]] = mapped_column(Text, nullable=True)

    # Human-readable formatted address from Google
    formatted_address: Mapped[Optional[str]] = mapped_column(String(400), nullable=True)