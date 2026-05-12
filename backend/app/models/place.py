"""
Universal Point of Interest (POI) model for Sri Lanka.

Covers every place category the app needs:
  accommodation | food | emergency | banking | transport
  shopping | parks | attraction

Designed to co-exist with the existing destinations / hotels / attractions
tables — those tables are unchanged.  This table is the catch-all for the
richer, broader coverage added by collect_sri_lanka_places.py.

Deduplication key: google_place_id (UNIQUE).  Every upsert checks this
column so re-running the collection script is safe and idempotent.
"""
from __future__ import annotations

from typing import Optional

from sqlalchemy import Boolean, Float, Index, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base


class Place(Base):
    __tablename__ = "places"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)

    # ── Google identity ───────────────────────────────────────────────────────
    google_place_id: Mapped[Optional[str]] = mapped_column(
        String(250), nullable=True, unique=True, index=True
    )

    name: Mapped[str] = mapped_column(String(400), nullable=False, index=True)

    # ── Two-level category system ─────────────────────────────────────────────
    #
    # category   (top-level)
    #   accommodation | food | emergency | banking | transport
    #   shopping | parks | attraction
    #
    # subcategory (fine-grained)
    #   accommodation → hotel | villa | resort | guesthouse | hostel | homestay
    #                   boutique_hotel | cottage | eco_lodge | camping | apartment
    #   food          → restaurant | cafe | bakery | bar | seafood | fine_dining
    #                   street_food | food_court | local
    #   emergency     → hospital | pharmacy | police | clinic | fire_station
    #   banking       → bank | atm
    #   transport     → fuel_station | ev_charging | bus_station | train_station
    #                   tuk_park | taxi_stand | transit
    #   shopping      → supermarket | grocery | mall | convenience | store
    #   parks         → park | garden | amusement | zoo | aquarium | stadium | gym
    #   attraction    → beach | waterfall | temple | mosque | church | museum
    #                   wildlife | viewpoint | hiking | heritage | landmark
    #                   cultural | art_gallery | nature | hidden_gem
    #
    category: Mapped[Optional[str]] = mapped_column(
        String(60), nullable=True, index=True
    )
    subcategory: Mapped[Optional[str]] = mapped_column(
        String(80), nullable=True, index=True
    )

    # ── Location ──────────────────────────────────────────────────────────────
    lat: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    lng: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    address: Mapped[Optional[str]] = mapped_column(String(500), nullable=True)

    # Nearest named destination (denormalised for fast grouping queries)
    destination_name: Mapped[Optional[str]] = mapped_column(
        String(150), nullable=True, index=True
    )

    # ── Google Places data ────────────────────────────────────────────────────
    rating: Mapped[Optional[float]] = mapped_column(Float, nullable=True)
    user_ratings_total: Mapped[Optional[int]] = mapped_column(
        Integer, nullable=True
    )
    price_level: Mapped[Optional[int]] = mapped_column(Integer, nullable=True)
    photo_url: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    phone: Mapped[Optional[str]] = mapped_column(String(40), nullable=True)
    website: Mapped[Optional[str]] = mapped_column(Text, nullable=True)
    business_status: Mapped[Optional[str]] = mapped_column(
        String(50), nullable=True
    )
    # open_now is a real-time field; stored at collection time as a hint only
    open_now: Mapped[Optional[bool]] = mapped_column(Boolean, nullable=True)

    # Raw Google types stored as a comma-separated string for re-categorisation
    # e.g. "lodging,point_of_interest,establishment"
    google_types: Mapped[Optional[str]] = mapped_column(Text, nullable=True)

    # ── Composite indexes for spatial + category queries ──────────────────────
    __table_args__ = (
        Index("ix_places_cat_lat_lng", "category", "lat", "lng"),
        Index("ix_places_lat_lng", "lat", "lng"),
        Index("ix_places_subcat", "category", "subcategory"),
    )
