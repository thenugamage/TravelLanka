from pydantic import BaseModel, EmailStr, Field
from typing import List, Optional


# --- Request Schemas ---

class UserCreate(BaseModel):
    """Schema for registering a new user."""
    email: EmailStr
    password: str = Field(..., min_length=8, description="Password must be at least 8 characters")
    full_name: Optional[str] = None


class UserLogin(BaseModel):
    """Schema for logging in (JSON body alternative to OAuth2 form)."""
    email: EmailStr
    password: str


# --- Response Schemas ---

class UserOut(BaseModel):
    """Public-facing user representation (no password)."""
    id: int
    email: EmailStr
    full_name: Optional[str] = None
    is_active: bool
    oauth_provider: Optional[str] = None

    model_config = {"from_attributes": True}


class UpdateProfileRequest(BaseModel):
    full_name: Optional[str] = None
    current_password: Optional[str] = None
    new_password: Optional[str] = Field(None, min_length=8)


# --- Token Schemas ---

class Token(BaseModel):
    """JWT token response."""
    access_token: str
    token_type: str = "bearer"


class TokenData(BaseModel):
    """Decoded token payload."""
    email: Optional[str] = None


# --- Preferences Schemas ---

class UserPreferences(BaseModel):
    """Travel preference defaults persisted per user."""
    start_location: Optional[str] = "Colombo"
    days: Optional[int] = 3
    budget_lkr: Optional[float] = 50000
    group_size: Optional[int] = 1
    pace: Optional[str] = "moderate"
    accommodation: Optional[str] = "mid-range"
    interests: Optional[List[str]] = ["Cultural"]
    food_prefs: Optional[List[str]] = []
    transport_prefs: Optional[List[str]] = []
    return_to_start: Optional[bool] = True
