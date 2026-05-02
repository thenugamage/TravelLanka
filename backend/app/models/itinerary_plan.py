from typing import Optional
from sqlalchemy import Integer, Float, String, DateTime, ForeignKey, func
from sqlalchemy.orm import Mapped, mapped_column
from sqlalchemy.dialects.postgresql import JSONB

from app.core.db import Base


class ItineraryPlan(Base):
    __tablename__ = "itinerary_plans"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    user_id: Mapped[Optional[int]] = mapped_column(
        Integer, ForeignKey("users.id", ondelete="SET NULL"), nullable=True, index=True
    )

    created_at: Mapped[str] = mapped_column(DateTime(timezone=True), server_default=func.now())

    # request inputs (for traceability)
    days: Mapped[int] = mapped_column(Integer)
    budget_lkr: Mapped[float] = mapped_column(Float)
    group_size: Mapped[int] = mapped_column(Integer)
    interests: Mapped[str] = mapped_column(String(300))  # stored as comma separated
    start_location: Mapped[str] = mapped_column(String(100))

    # outputs
    total_cost_lkr: Mapped[float] = mapped_column(Float)
    remaining_budget_lkr: Mapped[float] = mapped_column(Float)

    cost_breakdown: Mapped[dict] = mapped_column(JSONB)
    legs: Mapped[list] = mapped_column(JSONB)
    days_plan: Mapped[list] = mapped_column(JSONB)
    notes: Mapped[str] = mapped_column(String(500))