from datetime import timedelta
from typing import Annotated

import httpx
import jwt
from fastapi import APIRouter, Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer, OAuth2PasswordRequestForm
from pydantic import BaseModel
from sqlalchemy.orm import Session

from app.core import config
from app.core.db import get_db
from app.core.security import create_access_token, get_password_hash, verify_password
from app.models.user import User
from app.schemas.user import Token, TokenData, UserCreate, UserOut, UpdateProfileRequest, UserPreferences

router = APIRouter()

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/auth/login")
oauth2_scheme_optional = OAuth2PasswordBearer(tokenUrl="/auth/login", auto_error=False)


# ---------------------------------------------------------------------------
# Dependency: resolve the current authenticated user from a Bearer token
# ---------------------------------------------------------------------------

def get_current_user(
    token: Annotated[str, Depends(oauth2_scheme)],
    db: Session = Depends(get_db),
) -> User:
    credentials_exception = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Could not validate credentials",
        headers={"WWW-Authenticate": "Bearer"},
    )
    try:
        payload = jwt.decode(token, config.SECRET_KEY, algorithms=[config.ALGORITHM])
        email: str | None = payload.get("sub")
        if email is None:
            raise credentials_exception
        token_data = TokenData(email=email)
    except jwt.ExpiredSignatureError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token has expired",
            headers={"WWW-Authenticate": "Bearer"},
        )
    except jwt.PyJWTError:
        raise credentials_exception

    user = db.query(User).filter(User.email == token_data.email).first()
    if user is None:
        raise credentials_exception
    return user


def get_current_active_user(
    current_user: Annotated[User, Depends(get_current_user)],
) -> User:
    if not current_user.is_active:
        raise HTTPException(status_code=400, detail="Inactive user")
    return current_user


def get_optional_user(
    token: Annotated[str | None, Depends(oauth2_scheme_optional)],
    db: Session = Depends(get_db),
) -> User | None:
    """Returns the authenticated user if a valid token is supplied, otherwise None."""
    if not token:
        return None
    try:
        payload = jwt.decode(token, config.SECRET_KEY, algorithms=[config.ALGORITHM])
        email: str | None = payload.get("sub")
        if email is None:
            return None
        return db.query(User).filter(User.email == email).first()
    except (jwt.ExpiredSignatureError, jwt.PyJWTError):
        return None


# ---------------------------------------------------------------------------
# POST /auth/register
# ---------------------------------------------------------------------------

@router.post(
    "/register",
    response_model=UserOut,
    status_code=status.HTTP_201_CREATED,
    summary="Register a new user",
)
def register(user_in: UserCreate, db: Session = Depends(get_db)):
    existing = db.query(User).filter(User.email == user_in.email).first()
    if existing:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="An account with this email already exists.",
        )
    new_user = User(
        email=user_in.email,
        hashed_password=get_password_hash(user_in.password),
        full_name=user_in.full_name,
        is_active=True,
    )
    db.add(new_user)
    db.commit()
    db.refresh(new_user)
    return new_user


# ---------------------------------------------------------------------------
# POST /auth/login
# ---------------------------------------------------------------------------

@router.post(
    "/login",
    response_model=Token,
    summary="Login and receive a JWT access token",
)
def login(
    form_data: Annotated[OAuth2PasswordRequestForm, Depends()],
    db: Session = Depends(get_db),
):
    user = db.query(User).filter(User.email == form_data.username).first()
    if not user or not user.hashed_password:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect email or password",
            headers={"WWW-Authenticate": "Bearer"},
        )
    if not verify_password(form_data.password, user.hashed_password):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect email or password",
            headers={"WWW-Authenticate": "Bearer"},
        )
    if not user.is_active:
        raise HTTPException(status_code=400, detail="Account is disabled.")

    access_token = create_access_token(
        data={"sub": user.email},
        expires_delta=timedelta(minutes=config.ACCESS_TOKEN_EXPIRE_MINUTES),
    )
    return Token(access_token=access_token, token_type="bearer")


# ---------------------------------------------------------------------------
# POST /auth/google
# ---------------------------------------------------------------------------

class GoogleTokenRequest(BaseModel):
    id_token: str


@router.post(
    "/google",
    response_model=Token,
    summary="Sign in or register with a Google ID token",
)
async def google_login(payload: GoogleTokenRequest, db: Session = Depends(get_db)):
    # Verify the ID token with Google's public endpoint
    async with httpx.AsyncClient() as client:
        r = await client.get(
            "https://oauth2.googleapis.com/tokeninfo",
            params={"id_token": payload.id_token},
            timeout=10.0,
        )

    if r.status_code != 200:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid Google token. Please try again.",
        )

    info = r.json()
    email: str | None = info.get("email")
    if not email:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Google account has no email address.",
        )

    google_id: str = info.get("sub", "")
    name: str = info.get("name") or email.split("@")[0]

    # Find existing user or create a new OAuth user
    user = db.query(User).filter(User.email == email).first()
    if not user:
        user = User(
            email=email,
            full_name=name,
            hashed_password=None,
            oauth_provider="google",
            oauth_id=google_id,
            is_active=True,
        )
        db.add(user)
        db.commit()
        db.refresh(user)
    elif user.oauth_provider is None:
        # Existing email/password user — link Google to their account
        user.oauth_provider = "google"
        user.oauth_id = google_id
        db.commit()

    access_token = create_access_token(
        data={"sub": user.email},
        expires_delta=timedelta(minutes=config.ACCESS_TOKEN_EXPIRE_MINUTES),
    )
    return Token(access_token=access_token, token_type="bearer")


# ---------------------------------------------------------------------------
# GET /auth/me
# ---------------------------------------------------------------------------

@router.get(
    "/me",
    response_model=UserOut,
    summary="Get current authenticated user",
)
def get_me(current_user: Annotated[User, Depends(get_current_active_user)]):
    return current_user


@router.patch(
    "/me",
    response_model=UserOut,
    summary="Update display name or change password",
)
def update_me(
    body: UpdateProfileRequest,
    current_user: Annotated[User, Depends(get_current_active_user)],
    db: Session = Depends(get_db),
):
    if body.full_name is not None:
        current_user.full_name = body.full_name.strip() or current_user.full_name

    if body.new_password:
        if current_user.oauth_provider:
            raise HTTPException(
                status_code=400,
                detail="Password change is not available for Google-linked accounts.",
            )
        if not body.current_password or not verify_password(
            body.current_password, current_user.hashed_password or ""
        ):
            raise HTTPException(status_code=400, detail="Current password is incorrect.")
        current_user.hashed_password = get_password_hash(body.new_password)

    db.commit()
    db.refresh(current_user)
    return current_user


@router.delete(
    "/me",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Delete the current user's account",
)
def delete_me(
    current_user: Annotated[User, Depends(get_current_active_user)],
    db: Session = Depends(get_db),
):
    db.delete(current_user)
    db.commit()


# ---------------------------------------------------------------------------
# GET /auth/me/preferences  and  PATCH /auth/me/preferences
# ---------------------------------------------------------------------------

@router.get(
    "/me/preferences",
    response_model=UserPreferences,
    summary="Get the current user's travel preferences",
)
def get_preferences(
    current_user: Annotated[User, Depends(get_current_active_user)],
):
    prefs = current_user.preferences or {}
    return UserPreferences(**prefs)


@router.patch(
    "/me/preferences",
    response_model=UserPreferences,
    summary="Update the current user's travel preferences",
)
def update_preferences(
    body: UserPreferences,
    current_user: Annotated[User, Depends(get_current_active_user)],
    db: Session = Depends(get_db),
):
    existing = current_user.preferences or {}
    merged = {**existing, **body.model_dump(exclude_unset=True)}
    current_user.preferences = merged
    db.commit()
    db.refresh(current_user)
    return UserPreferences(**(current_user.preferences or {}))
