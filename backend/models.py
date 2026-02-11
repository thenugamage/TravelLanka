"""
SQLAlchemy models for TravelLanka database.
Defines all database tables and relationships.
"""
from datetime import datetime
from sqlalchemy import (
    Column, Integer, String, Text, DateTime, Float, Boolean, 
    ForeignKey, JSON, Enum as SQLEnum
)
from sqlalchemy.orm import relationship
import enum

from database import Base


class UserRole(str, enum.Enum):
    """User role enumeration."""
    USER = "user"
    ADMIN = "admin"


class ConversationStatus(str, enum.Enum):
    """Conversation status enumeration."""
    ACTIVE = "active"
    COMPLETED = "completed"
    ABANDONED = "abandoned"


class ItineraryStatus(str, enum.Enum):
    """Itinerary status enumeration."""
    DRAFT = "draft"
    GENERATED = "generated"
    REFINED = "refined"
    FINALIZED = "finalized"


class TransportMode(str, enum.Enum):
    """Transport mode enumeration."""
    BUS = "bus"
    TRAIN = "train"
    CAR = "car"
    TAXI = "taxi"
    TUKTUK = "tuktuk"
    FLIGHT = "flight"


class User(Base):
    """
    User model - stores user account information.
    Authentication is handled via Firebase, this stores profile data.
    """
    __tablename__ = "users"
    
    id = Column(Integer, primary_key=True, index=True)
    firebase_uid = Column(String(128), unique=True, nullable=False, index=True)
    email = Column(String(255), unique=True, nullable=False, index=True)
    display_name = Column(String(255))
    role = Column(SQLEnum(UserRole), default=UserRole.USER, nullable=False)
    
    # User profile fields (Week 2 additions)
    country = Column(String(100))  # User's country
    default_budget = Column(Integer)  # Default budget in LKR for trip planning
    travel_style = Column(String(50))  # e.g., "relaxed", "moderate", "adventurous"
    transport_preference = Column(String(50))  # e.g., "public", "private", "mixed"
    
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow, nullable=False)
    
    # Relationships
    conversations = relationship("Conversation", back_populates="user", cascade="all, delete-orphan")
    itineraries = relationship("Itinerary", back_populates="user", cascade="all, delete-orphan")


class Conversation(Base):
    """
    Conversation model - tracks user conversation sessions.
    Each conversation represents one planning session.
    """
    __tablename__ = "conversations"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id"), nullable=False, index=True)
    status = Column(SQLEnum(ConversationStatus), default=ConversationStatus.ACTIVE, nullable=False)
    
    # Conversation state tracking (Week 3 addition)
    state = Column(String(50), default="greeting")  # Current conversation state
    
    # Extracted constraints (stored as JSON for flexibility)
    constraints = Column(JSON, default={})
    
    started_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    completed_at = Column(DateTime, nullable=True)
    
    # Relationships
    user = relationship("User", back_populates="conversations")
    messages = relationship("Message", back_populates="conversation", cascade="all, delete-orphan", order_by="Message.created_at")
    itineraries = relationship("Itinerary", back_populates="conversation", cascade="all, delete-orphan")


class Message(Base):
    """
    Message model - stores individual messages in a conversation.
    Includes both user messages and AI assistant responses.
    """
    __tablename__ = "messages"
    
    id = Column(Integer, primary_key=True, index=True)
    conversation_id = Column(Integer, ForeignKey("conversations.id"), nullable=False, index=True)
    
    # Message content
    role = Column(String(20), nullable=False)  # 'user' or 'assistant'
    content = Column(Text, nullable=False)
    
    # Metadata
    metadata = Column(JSON, default={})  # Store additional data like extracted constraints
    
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    
    # Relationships
    conversation = relationship("Conversation", back_populates="messages")


class Destination(Base):
    """
    Destination model - stores information about places in Sri Lanka.
    Pre-populated with tourist destinations, cities, attractions.
    """
    __tablename__ = "destinations"
    
    id = Column(Integer, primary_key=True, index=True)
    
    # Basic information
    name = Column(String(255), nullable=False, index=True)
    description = Column(Text)
    category = Column(String(100))  # e.g., 'beach', 'historical', 'wildlife', 'cultural'
    
    # Location
    district = Column(String(100), index=True)
    province = Column(String(100))
    latitude = Column(Float)
    longitude = Column(Float)
    
    # Visit information
    estimated_duration_hours = Column(Float)  # Typical visit duration
    best_season = Column(String(100))  # When to visit
    
    # Costs (in LKR)
    entrance_fee_local = Column(Integer, default=0)
    entrance_fee_foreign = Column(Integer, default=0)
    average_activity_cost = Column(Integer, default=0)
    
    # Metadata
    tags = Column(JSON, default=[])  # Additional searchable tags
    image_urls = Column(JSON, default=[])  # URLs to destination images
    
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow, nullable=False)


class TransportRoute(Base):
    """
    Transport route model - stores transport options between destinations.
    Includes various modes of transport with durations and costs.
    """
    __tablename__ = "transport_routes"
    
    id = Column(Integer, primary_key=True, index=True)
    
    # Route endpoints
    from_destination_id = Column(Integer, ForeignKey("destinations.id"), nullable=False, index=True)
    to_destination_id = Column(Integer, ForeignKey("destinations.id"), nullable=False, index=True)
    
    # Transport details
    mode = Column(SQLEnum(TransportMode), nullable=False)
    duration_minutes = Column(Integer, nullable=False)  # Realistic travel time
    distance_km = Column(Float)
    
    # Costs (in LKR)
    cost_min = Column(Integer)  # Minimum cost for this route/mode
    cost_max = Column(Integer)  # Maximum cost for this route/mode
    
    # Additional information
    notes = Column(Text)  # E.g., "Scenic train route", "Highway route"
    frequency = Column(String(100))  # E.g., "Every hour", "3 times daily"
    
    # Relationships
    from_destination = relationship("Destination", foreign_keys=[from_destination_id])
    to_destination = relationship("Destination", foreign_keys=[to_destination_id])


class Itinerary(Base):
    """
    Itinerary model - stores generated travel itineraries.
    Each itinerary is a complete travel plan with destinations and schedule.
    """
    __tablename__ = "itineraries"
    
    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id"), nullable=False, index=True)
    conversation_id = Column(Integer, ForeignKey("conversations.id"), nullable=False, index=True)
    
    status = Column(SQLEnum(ItineraryStatus), default=ItineraryStatus.DRAFT, nullable=False)
    
    # Itinerary summary
    title = Column(String(255))
    duration_days = Column(Integer, nullable=False)
    total_budget_lkr = Column(Integer, nullable=False)
    
    # Complete itinerary data (stored as JSON)
    # Structure: {
    #   "days": [
    #     {
    #       "day": 1,
    #       "destinations": [...],
    #       "transport": [...],
    #       "accommodation": {...},
    #       "meals": [...],
    #       "activities": [...],
    #       "daily_cost": 15000
    #     }
    #   ],
    #   "summary": {...}
    # }
    itinerary_data = Column(JSON, nullable=False)
    
    # Metadata
    generation_metadata = Column(JSON, default={})  # AI generation params, constraints used
    
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    updated_at = Column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow, nullable=False)
    
    # Relationships
    user = relationship("User", back_populates="itineraries")
    conversation = relationship("Conversation", back_populates="itineraries")
