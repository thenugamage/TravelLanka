from sqlalchemy import Boolean, Column, Integer, JSON, String
from app.core.db import Base


class User(Base):
    """SQLAlchemy model for registered users."""

    __tablename__ = "users"

    id = Column(Integer, primary_key=True, index=True)
    email = Column(String(255), unique=True, index=True, nullable=False)
    hashed_password = Column(String(255), nullable=True)   # nullable for OAuth users
    full_name = Column(String(255), nullable=True)
    is_active = Column(Boolean, default=True, nullable=False)
    oauth_provider = Column(String(50), nullable=True)     # "google" | None
    oauth_id = Column(String(255), nullable=True)          # Google sub ID
    preferences = Column(JSON, nullable=True)              # travel preferences blob
