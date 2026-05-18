from sqlalchemy import Integer, Float, String, Text
from sqlalchemy.orm import Mapped, mapped_column
from app.core.db import Base


class BusSchedule(Base):
    __tablename__ = "bus_schedules"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    route_no: Mapped[str] = mapped_column(String(30))
    route_name: Mapped[str] = mapped_column(String(150))
    from_city: Mapped[str] = mapped_column(String(100), index=True)
    to_city: Mapped[str] = mapped_column(String(100), index=True)
    departure_time: Mapped[str] = mapped_column(String(5))   # "08:40"
    arrival_time: Mapped[str | None] = mapped_column(String(5), nullable=True)
    duration_hours: Mapped[float | None] = mapped_column(Float, nullable=True)
    service_class: Mapped[str | None] = mapped_column(String(50), nullable=True)  # Normal / Semi Luxury / Luxury / AC / Expressway
    operator: Mapped[str | None] = mapped_column(String(100), nullable=True)      # SLTB / Private
    via_stops: Mapped[str | None] = mapped_column(Text, nullable=True)            # JSON array string
    day_type: Mapped[str] = mapped_column(String(20), default="all")              # all / weekday / weekend
