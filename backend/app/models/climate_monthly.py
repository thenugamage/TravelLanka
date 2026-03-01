from sqlalchemy import Column, Integer, Float, ForeignKey, UniqueConstraint
from sqlalchemy.orm import relationship
from app.core.db import Base


class ClimateMonthly(Base):
    __tablename__ = "climate_monthly"
    __table_args__ = (
        UniqueConstraint("destination_id", "month", name="uq_climate_destination_month"),
    )

    id = Column(Integer, primary_key=True, index=True)
    destination_id = Column(Integer, ForeignKey("destinations.id"), nullable=False)

    month = Column(Integer, nullable=False)  # 1-12
    avg_temp_c = Column(Float, nullable=True)
    rainfall_mm = Column(Float, nullable=True)
    humidity_pct = Column(Float, nullable=True)

    destination = relationship("Destination", backref="climate_monthly")