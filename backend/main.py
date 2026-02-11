"""
TravelLanka FastAPI Application
Main entry point for the backend API.
"""
from fastapi import FastAPI, Depends, HTTPException, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from sqlalchemy.orm import Session
from typing import List, Optional
from datetime import datetime

from config import settings
from database import get_db, engine, Base
from models import (
    User, Conversation, Message, Destination, TransportRoute, Itinerary,
    ConversationStatus, ItineraryStatus
)
from ai.conversation_manager import ConversationManager, ConversationState
from ai.constraint_extractor import ConstraintExtractor
from ai.itinerary_generator import ItineraryGenerator
from auth.firebase import firebase_auth
from auth.dependencies import get_current_user_from_token, get_optional_user


# Create database tables
Base.metadata.create_all(bind=engine)

# Initialize Firebase Authentication
firebase_auth.initialize()

# Initialize FastAPI app
app = FastAPI(
    title="TravelLanka API",
    description="AI-powered travel itinerary planner for Sri Lanka",
    version="1.0.0",
    debug=settings.APP_DEBUG
)

# Configure CORS
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.CORS_ORIGINS,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Initialize AI components
conversation_manager = ConversationManager()
constraint_extractor = ConstraintExtractor()


# ==================== Pydantic Schemas ====================
from pydantic import BaseModel, EmailStr


class UserCreate(BaseModel):
    """Schema for user creation."""
    firebase_uid: str
    email: EmailStr
    display_name: Optional[str] = None


class UserResponse(BaseModel):
    """Schema for user response."""
    id: int
    firebase_uid: str
    email: str
    display_name: Optional[str]
    country: Optional[str]
    default_budget: Optional[int]
    travel_style: Optional[str]
    transport_preference: Optional[str]
    created_at: datetime
    
    class Config:
        from_attributes = True


class UserProfileUpdate(BaseModel):
    """Schema for updating user profile."""
    display_name: Optional[str] = None
    country: Optional[str] = None
    default_budget: Optional[int] = None
    travel_style: Optional[str] = None
    transport_preference: Optional[str] = None


class ConversationCreate(BaseModel):
    """Schema for starting a new conversation."""
    user_id: int


class ConversationResponse(BaseModel):
    """Schema for conversation response."""
    id: int
    user_id: int
    status: str
    constraints: dict
    started_at: datetime
    
    class Config:
        from_attributes = True


class MessageCreate(BaseModel):
    """Schema for creating a message."""
    conversation_id: int
    content: str


class MessageResponse(BaseModel):
    """Schema for message response."""
    id: int
    conversation_id: int
    role: str
    content: str
    created_at: datetime
    metadata: dict
    
    class Config:
        from_attributes = True


class DestinationResponse(BaseModel):
    """Schema for destination response."""
    id: int
    name: str
    description: Optional[str]
    category: Optional[str]
    district: Optional[str]
    
    class Config:
        from_attributes = True


# ==================== Health Check ====================

@app.get("/")
async def root():
    """Root endpoint - health check."""
    return {
        "status": "ok",
        "service": "TravelLanka API",
        "version": "1.0.0",
        "environment": settings.APP_ENV
    }


@app.get("/health")
async def health_check():
    """Health check endpoint."""
    return {
        "status": "healthy",
        "timestamp": datetime.utcnow().isoformat(),
        "database": "connected"
    }


# ==================== User Endpoints ====================

@app.post("/api/users", response_model=UserResponse, status_code=status.HTTP_201_CREATED)
async def create_user(user_data: UserCreate, db: Session = Depends(get_db)):
    """
    Create a new user.
    Called after Firebase authentication.
    """
    # Check if user already exists
    existing_user = db.query(User).filter(User.firebase_uid == user_data.firebase_uid).first()
    if existing_user:
        return existing_user
    
    # Create new user
    user = User(
        firebase_uid=user_data.firebase_uid,
        email=user_data.email,
        display_name=user_data.display_name
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    
    return user


@app.get("/api/users/{user_id}", response_model=UserResponse)
async def get_user(user_id: int, db: Session = Depends(get_db)):
    """Get user by ID."""
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    return user


@app.get("/api/users/firebase/{firebase_uid}", response_model=UserResponse)
async def get_user_by_firebase_uid(firebase_uid: str, db: Session = Depends(get_db)):
    """Get user by Firebase UID."""
    user = db.query(User).filter(User.firebase_uid == firebase_uid).first()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    return user


@app.get("/api/users/me", response_model=UserResponse)
async def get_current_user_profile(
    current_user: User = Depends(get_current_user_from_token)
):
    """
    Get current authenticated user's profile.
    
    This is a PROTECTED route - requires valid Firebase token.
    The token is automatically extracted and validated by the dependency.
    
    Headers required:
        Authorization: Bearer <firebase_id_token>
    """
    return current_user


@app.patch("/api/users/me", response_model=UserResponse)
async def update_current_user_profile(
    profile_update: UserProfileUpdate,
    current_user: User = Depends(get_current_user_from_token),
    db: Session = Depends(get_db)
):
    """
    Update current authenticated user's profile.
    
    This is a PROTECTED route - requires valid Firebase token.
    
    Allows updating:
    - display_name
    - country
    - default_budget (in LKR)
    - travel_style (relaxed/moderate/adventurous)
    - transport_preference (public/private/mixed)
    
    Headers required:
        Authorization: Bearer <firebase_id_token>
    """
    # Update only provided fields
    update_data = profile_update.dict(exclude_unset=True)
    
    for field, value in update_data.items():
        setattr(current_user, field, value)
    
    db.commit()
    db.refresh(current_user)
    
    return current_user


# ==================== Conversation Endpoints ====================

@app.post("/api/conversations", response_model=ConversationResponse, status_code=status.HTTP_201_CREATED)
async def create_conversation(
    conv_data: ConversationCreate,
    current_user: User = Depends(get_current_user_from_token),
    db: Session = Depends(get_db)
):
    """
    Start a new conversation.
    Creates a conversation and returns an AI greeting.
    
    PROTECTED ROUTE - Requires authentication.
    Conversation is automatically associated with authenticated user.
    
    Headers required:
        Authorization: Bearer <firebase_id_token>
    """
    # Use authenticated user (ignore conv_data.user_id for security)
    user = current_user
    
    # Create conversation for authenticated user
    conversation = Conversation(
        user_id=user.id,
        status=ConversationStatus.ACTIVE
    )
    db.add(conversation)
    db.commit()
    db.refresh(conversation)
    
    # Create greeting message
    greeting = conversation_manager.get_greeting()
    message = Message(
        conversation_id=conversation.id,
        role="assistant",
        content=greeting
    )
    db.add(message)
    db.commit()
    
    return conversation


@app.get("/api/conversations/{conversation_id}", response_model=ConversationResponse)
async def get_conversation(
    conversation_id: int,
    current_user: User = Depends(get_current_user_from_token),
    db: Session = Depends(get_db)
):
    """
    Get conversation by ID.
    
    PROTECTED ROUTE - User can only access their own conversations.
    """
    conversation = db.query(Conversation).filter(
        Conversation.id == conversation_id,
        Conversation.user_id == current_user.id
    ).first()
    
    if not conversation:
        raise HTTPException(status_code=404, detail="Conversation not found")
    
    return conversation


@app.get("/api/conversations/{conversation_id}/messages", response_model=List[MessageResponse])
async def get_conversation_messages(
    conversation_id: int,
    current_user: User = Depends(get_current_user_from_token),
    db: Session = Depends(get_db)
):
    """
    Get all messages in a conversation.
    
    PROTECTED ROUTE - User can only access messages from their own conversations.
    """
    # Verify conversation belongs to user
    conversation = db.query(Conversation).filter(
        Conversation.id == conversation_id,
        Conversation.user_id == current_user.id
    ).first()
    
    if not conversation:
        raise HTTPException(status_code=404, detail="Conversation not found")
    
    messages = db.query(Message).filter(
        Message.conversation_id == conversation_id
    ).order_by(Message.created_at).all()
    
    return messages


# ==================== Message Endpoints ====================

@app.post("/api/messages", response_model=MessageResponse, status_code=status.HTTP_201_CREATED)
async def create_message(
    msg_data: MessageCreate,
    current_user: User = Depends(get_current_user_from_token),
    db: Session = Depends(get_db)
):
    """
    Send a user message and get AI response.
    This is the main conversation endpoint.
    
    PROTECTED ROUTE - User can only send messages to their own conversations.
    
    Headers required:
        Authorization: Bearer <firebase_id_token>
    """
    # Get conversation and verify ownership
    conversation = db.query(Conversation).filter(
        Conversation.id == msg_data.conversation_id,
        Conversation.user_id == current_user.id
    ).first()
    
    if not conversation:
        raise HTTPException(status_code=404, detail="Conversation not found or access denied")
    
    if conversation.status != ConversationStatus.ACTIVE:
        raise HTTPException(status_code=400, detail="Conversation is not active")
    
    # Save user message
    user_message = Message(
        conversation_id=msg_data.conversation_id,
        role="user",
        content=msg_data.content
    )
    db.add(user_message)
    db.commit()
    
    # Get conversation history
    messages = db.query(Message).filter(
        Message.conversation_id == msg_data.conversation_id
    ).order_by(Message.created_at).all()
    
    message_history = [
        {"role": msg.role, "content": msg.content}
        for msg in messages
    ]
    
    # Extract/update constraints with completeness check
    current_constraints = conversation.constraints or {}
    updated_constraints, is_complete = constraint_extractor.extract_constraints(
        message_history,
        current_constraints
    )
    
    # Update conversation constraints
    conversation.constraints = updated_constraints
    
    # Get missing constraints for context
    missing_constraints = constraint_extractor.get_missing_constraints(updated_constraints)
    
    # Determine current and next state
    current_state = conversation.state or "greeting"
    has_itinerary = db.query(Itinerary).filter(
        Itinerary.conversation_id == conversation.id
    ).first() is not None
    
    next_state = conversation_manager.determine_next_state(
        current_state,
        updated_constraints,
        is_complete,
        has_itinerary
    )
    
    # Update conversation state
    conversation.state = next_state.value
    db.commit()
    
    # Check if we should generate itinerary
    itinerary_generated = False
    if conversation_manager.should_generate_itinerary(next_state.value, is_complete):
        try:
            # Generate itinerary
            itinerary_gen = ItineraryGenerator(db, constraint_extractor.client)
            itinerary_data = itinerary_gen.generate_itinerary(updated_constraints)
            
            # Save itinerary to database
            new_itinerary = Itinerary(
                user_id=current_user.id,
                conversation_id=conversation.id,
                status=ItineraryStatus.GENERATED,
                title=itinerary_data["title"],
                duration_days=itinerary_data["total_days"],
                total_budget_lkr=itinerary_data["total_cost"],
                itinerary_data=itinerary_data,
                generation_metadata={
                    "constraints": updated_constraints,
                    "generated_at": datetime.utcnow().isoformat()
                }
            )
            db.add(new_itinerary)
            db.commit()
            
            itinerary_generated = True
            
            # Generate natural summary
            natural_summary = itinerary_gen.generate_natural_summary(itinerary_data)
            
            # Update state to presenting
            conversation.state = ConversationState.PRESENTING_ITINERARY.value
            db.commit()
            
            # Inform user about generated itinerary
            ai_response = f"{natural_summary}\n\nI've created a complete {itinerary_data['total_days']}-day itinerary for you! The total cost is LKR {itinerary_data['total_cost']:,} (your budget was LKR {itinerary_data['budget']:,}). Would you like to see the details or make any changes?"
            
        except Exception as e:
            print(f"Error generating itinerary: {e}")
            # Fallback response
            ai_response = conversation_manager.generate_response(
                message_history,
                updated_constraints,
                ConversationState(next_state),
                missing_constraints,
                False
            )
    else:
        # Generate conversational AI response
        ai_response = conversation_manager.generate_response(
            message_history,
            updated_constraints,
            ConversationState(next_state),
            missing_constraints,
            itinerary_generated
        )
    
    # Save AI response
    assistant_message = Message(
        conversation_id=msg_data.conversation_id,
        role="assistant",
        content=ai_response,
        metadata={
            "state": next_state.value,
            "constraints": updated_constraints,
            "is_complete": is_complete,
            "missing": missing_constraints,
            "itinerary_generated": itinerary_generated
        }
    )
    db.add(assistant_message)
    db.commit()
    db.refresh(assistant_message)
    
    return assistant_message


# ==================== Destination Endpoints ====================

@app.get("/api/destinations", response_model=List[DestinationResponse])
async def get_destinations(
    category: Optional[str] = None,
    district: Optional[str] = None,
    limit: int = 50,
    db: Session = Depends(get_db)
):
    """
    Get destinations with optional filtering.
    """
    query = db.query(Destination)
    
    if category:
        query = query.filter(Destination.category == category)
    if district:
        query = query.filter(Destination.district == district)
    
    destinations = query.limit(limit).all()
    return destinations


@app.get("/api/destinations/{destination_id}")
async def get_destination(destination_id: int, db: Session = Depends(get_db)):
    """Get destination by ID."""
    destination = db.query(Destination).filter(Destination.id == destination_id).first()
    if not destination:
        raise HTTPException(status_code=404, detail="Destination not found")
    return destination


# ==================== Itinerary Endpoints (Placeholder) ====================

@app.get("/api/itineraries/user/{user_id}")
async def get_user_itineraries(
    user_id: int,
    current_user: User = Depends(get_current_user_from_token),
    db: Session = Depends(get_db)
):
    """
    Get all itineraries for a user.
    
    PROTECTED ROUTE - Users can only access their own itineraries.
    """
    # Verify user is requesting their own itineraries
    if user_id != current_user.id:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Access denied: You can only view your own itineraries"
        )
    
    itineraries = db.query(Itinerary).filter(Itinerary.user_id == user_id).all()
    return itineraries


@app.get("/api/itineraries/me")
async def get_my_itineraries(
    current_user: User = Depends(get_current_user_from_token),
    db: Session = Depends(get_db)
):
    """
    Get all itineraries for the authenticated user.
    
    PROTECTED ROUTE - Returns itineraries for current user.
    
    Headers required:
        Authorization: Bearer <firebase_id_token>
    """
    itineraries = db.query(Itinerary).filter(Itinerary.user_id == current_user.id).all()
    return itineraries


# ==================== Error Handlers ====================

@app.exception_handler(HTTPException)
async def http_exception_handler(request, exc):
    """Handle HTTP exceptions."""
    return JSONResponse(
        status_code=exc.status_code,
        content={"error": exc.detail}
    )


@app.exception_handler(Exception)
async def general_exception_handler(request, exc):
    """Handle general exceptions."""
    if settings.APP_DEBUG:
        raise exc
    return JSONResponse(
        status_code=500,
        content={"error": "Internal server error"}
    )


# ==================== Run Application ====================

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(
        "main:app",
        host="0.0.0.0",
        port=8000,
        reload=settings.APP_DEBUG
    )
