from sqlalchemy import Integer, Float, String, ForeignKey
from sqlalchemy.orm import Mapped, mapped_column
from app.core.db import Base

class TransportEdge(Base):
    __tablename__ = "transport_edges"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)

    from_destination_id: Mapped[int] = mapped_column(Integer, ForeignKey("destinations.id"))
    to_destination_id: Mapped[int] = mapped_column(Integer, ForeignKey("destinations.id"))

    transport_type: Mapped[str] = mapped_column(String(50))  # bus/train/tuk
    duration_hours: Mapped[float] = mapped_column(Float)
    cost_lkr: Mapped[float] = mapped_column(Float)