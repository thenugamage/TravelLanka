from sqlalchemy import Column, Integer, Float, ForeignKey
from sqlalchemy.orm import relationship
from app.core.db import Base


class ReviewsAgg(Base):
    __tablename__ = "reviews_agg"

    destination_id = Column(Integer, ForeignKey("destinations.id"), primary_key=True)

    review_count = Column(Integer, nullable=True)
    avg_rating = Column(Float, nullable=True)
    sentiment_score = Column(Float, nullable=True)  # -1..1

    destination = relationship("Destination", backref="reviews_agg")