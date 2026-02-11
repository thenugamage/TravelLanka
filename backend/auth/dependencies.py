"""
Authentication dependencies for FastAPI.
Provides dependency functions for protected routes.
"""
from typing import Optional
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from sqlalchemy.orm import Session

from database import get_db
from models import User
from auth.firebase import firebase_auth


# HTTP Bearer token scheme
security = HTTPBearer()


async def get_current_user_from_token(
    credentials: HTTPAuthorizationCredentials = Depends(security),
    db: Session = Depends(get_db)
) -> User:
    """
    Dependency: Extract and validate Firebase token, return current user.
    
    This is the main authentication dependency used to protect routes.
    
    Flow:
    1. Extract Bearer token from Authorization header
    2. Verify token with Firebase Admin SDK
    3. Get or create user in local database
    4. Return User object
    
    Args:
        credentials: HTTP Bearer credentials from request header
        db: Database session
    
    Returns:
        User object from database
    
    Raises:
        HTTPException 401: If token is invalid or user cannot be created
    
    ACADEMIC NOTE: This dependency is injected into protected route handlers.
    FastAPI automatically calls this before the route handler, ensuring only
    authenticated requests reach protected endpoints.
    
    Example usage in route:
        @app.get("/api/protected")
        async def protected_route(current_user: User = Depends(get_current_user_from_token)):
            return {"user_id": current_user.id}
    """
    # Extract the token
    token = credentials.credentials
    
    # Verify token with Firebase
    try:
        decoded_token = firebase_auth.verify_token(token)
    except HTTPException:
        raise
    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Authentication failed: {str(e)}"
        )
    
    # Extract Firebase UID
    firebase_uid = decoded_token.get("uid")
    if not firebase_uid:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid token: missing user ID"
        )
    
    # Get or create user in database
    user = get_or_create_user(db, decoded_token)
    
    return user


def get_or_create_user(db: Session, decoded_token: dict) -> User:
    """
    Get existing user or create new user from Firebase token.
    
    This implements auto-registration: when a user authenticates with Firebase
    for the first time, we automatically create their profile in our database.
    
    Args:
        db: Database session
        decoded_token: Decoded Firebase token with user claims
    
    Returns:
        User object (existing or newly created)
    
    ACADEMIC NOTE: This pattern allows seamless onboarding. Users authenticate
    via Firebase on the client, and their profile is automatically created in
    our database on first API call. This separates authentication (Firebase)
    from application data (PostgreSQL).
    """
    firebase_uid = decoded_token.get("uid")
    email = decoded_token.get("email")
    display_name = decoded_token.get("name") or decoded_token.get("display_name")
    
    # Try to find existing user
    user = db.query(User).filter(User.firebase_uid == firebase_uid).first()
    
    if user:
        # User exists, return it
        return user
    
    # User doesn't exist, create new user
    if not email:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Email is required for user creation"
        )
    
    # Check if email is already used (shouldn't happen, but safety check)
    existing_email_user = db.query(User).filter(User.email == email).first()
    if existing_email_user:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Email already registered with different Firebase account"
        )
    
    # Create new user
    new_user = User(
        firebase_uid=firebase_uid,
        email=email,
        display_name=display_name
    )
    
    db.add(new_user)
    db.commit()
    db.refresh(new_user)
    
    print(f"✅ Auto-created user: {email} (Firebase UID: {firebase_uid})")
    
    return new_user


async def get_optional_user(
    credentials: Optional[HTTPAuthorizationCredentials] = Depends(HTTPBearer(auto_error=False)),
    db: Session = Depends(get_db)
) -> Optional[User]:
    """
    Optional authentication dependency.
    
    Returns user if valid token provided, None otherwise.
    Useful for endpoints that have different behavior for authenticated users.
    
    Args:
        credentials: Optional HTTP Bearer credentials
        db: Database session
    
    Returns:
        User object if authenticated, None otherwise
    """
    if not credentials:
        return None
    
    try:
        decoded_token = firebase_auth.verify_token(credentials.credentials)
        user = get_or_create_user(db, decoded_token)
        return user
    except:
        return None
