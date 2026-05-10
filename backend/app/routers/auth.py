import secrets
import smtplib
from datetime import datetime, timedelta, timezone
from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText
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

# ---------------------------------------------------------------------------
# In-memory email OTP store
# Keyed by email address. Works for single-worker (dev) deployments.
# Swap for Redis in a multi-worker production setup.
# ---------------------------------------------------------------------------

_email_otps: dict[str, dict] = {}
_OTP_EXPIRY_MINUTES = 10


def _gen_otp() -> str:
    """Cryptographically secure 6-digit code."""
    return f"{secrets.randbelow(900000) + 100000}"


def _store_otp(email: str, code: str) -> None:
    _email_otps[email] = {
        "code": code,
        "expires_at": datetime.now(timezone.utc) + timedelta(minutes=_OTP_EXPIRY_MINUTES),
    }


def _check_and_consume_otp(email: str, code: str) -> bool:
    """Returns True and deletes the entry if the code matches and is unexpired."""
    entry = _email_otps.get(email)
    if not entry:
        return False
    if datetime.now(timezone.utc) > entry["expires_at"]:
        _email_otps.pop(email, None)
        return False
    if entry["code"] != code:
        return False
    _email_otps.pop(email, None)   # one-time use
    return True


def _send_otp_email(to_email: str, code: str) -> None:
    """
    Sends a branded OTP email via SMTP.
    Falls back to console logging when SMTP_USER / SMTP_PASSWORD are not set
    (safe for local development).
    """
    smtp_from = config.SMTP_FROM or config.SMTP_USER or "noreply@travellanka.com"

    if not config.SMTP_USER or not config.SMTP_PASSWORD:
        # Dev-mode: print code so the developer can copy it
        print(f"\n{'='*50}")
        print(f"  [DEV] Email OTP for {to_email}:  {code}")
        print(f"{'='*50}\n")
        return

    msg = MIMEMultipart("alternative")
    msg["Subject"] = "TravelLanka – Your Verification Code"
    msg["From"]    = smtp_from
    msg["To"]      = to_email

    plain = (
        f"Your TravelLanka verification code is: {code}\n\n"
        f"This code expires in {_OTP_EXPIRY_MINUTES} minutes. "
        "Do not share it with anyone."
    )
    html = f"""
<html>
<body style="margin:0;padding:0;background:#0E1320;font-family:sans-serif;">
  <table width="100%" cellpadding="0" cellspacing="0" style="background:#0E1320;padding:40px 0;">
    <tr><td align="center">
      <table width="440" cellpadding="0" cellspacing="0"
             style="background:#1A2035;border-radius:20px;overflow:hidden;">
        <tr>
          <td align="center" style="padding:32px 32px 0;">
            <h2 style="color:#40C9A2;margin:0 0 6px;">TravelLanka</h2>
            <p style="color:#888;margin:0 0 28px;font-size:14px;">Email Verification</p>
            <p style="color:#DDDDDD;font-size:15px;margin:0 0 20px;">
              Use the code below to verify your email address.
            </p>
          </td>
        </tr>
        <tr>
          <td align="center" style="padding:0 32px;">
            <div style="background:#0E1320;border-radius:14px;padding:22px 32px;
                        letter-spacing:14px;font-size:38px;font-weight:bold;
                        color:#2176FF;font-family:monospace;">
              {code}
            </div>
          </td>
        </tr>
        <tr>
          <td align="center" style="padding:24px 32px 32px;">
            <p style="color:#666;font-size:13px;margin:0;">
              This code expires in <strong style="color:#FDFFFC;">{_OTP_EXPIRY_MINUTES} minutes</strong>.
              Do not share it with anyone.
            </p>
          </td>
        </tr>
      </table>
    </td></tr>
  </table>
</body>
</html>
    """

    msg.attach(MIMEText(plain, "plain"))
    msg.attach(MIMEText(html, "html"))

    if config.SMTP_PORT == 465:
        with smtplib.SMTP_SSL(config.SMTP_HOST, config.SMTP_PORT) as srv:
            srv.login(config.SMTP_USER, config.SMTP_PASSWORD)
            srv.send_message(msg)
    else:
        with smtplib.SMTP(config.SMTP_HOST, config.SMTP_PORT) as srv:
            srv.ehlo()
            srv.starttls()
            srv.login(config.SMTP_USER, config.SMTP_PASSWORD)
            srv.send_message(msg)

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
    if not payload.id_token:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="No ID token provided.",
        )

    # Verify the ID token with Google's tokeninfo endpoint.
    # Wrap in explicit exception handling so that any network / SSL error
    # returns a proper HTTP response instead of crashing uvicorn.
    try:
        async with httpx.AsyncClient(timeout=10.0) as client:
            r = await client.get(
                "https://oauth2.googleapis.com/tokeninfo",
                params={"id_token": payload.id_token},
            )
    except httpx.TimeoutException:
        raise HTTPException(
            status_code=status.HTTP_504_GATEWAY_TIMEOUT,
            detail="Google token verification timed out. Please try again.",
        )
    except httpx.RequestError as exc:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail=f"Could not reach Google to verify your sign-in. Please try again. ({type(exc).__name__})",
        )

    if r.status_code != 200:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired Google token. Please sign in again.",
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


# ---------------------------------------------------------------------------
# POST /auth/send-email-otp
# ---------------------------------------------------------------------------

class EmailOtpRequest(BaseModel):
    email: str


@router.post(
    "/send-email-otp",
    summary="Generate and email a 6-digit OTP to the given address",
)
def send_email_otp(body: EmailOtpRequest):
    code = _gen_otp()
    _store_otp(body.email, code)
    try:
        _send_otp_email(body.email, code)
    except Exception as exc:
        # Keep the code in the store so the client can retry without a new
        # code being generated if the error was transient.
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=(
                "Failed to send verification email. "
                "Check server SMTP configuration (SMTP_USER / SMTP_PASSWORD)."
            ),
        ) from exc
    return {"message": "OTP sent"}


# ---------------------------------------------------------------------------
# POST /auth/verify-email-otp
# ---------------------------------------------------------------------------

class EmailOtpVerifyRequest(BaseModel):
    email: str
    code: str


@router.post(
    "/verify-email-otp",
    summary="Verify the 6-digit email OTP",
)
def verify_email_otp(body: EmailOtpVerifyRequest):
    if not _check_and_consume_otp(body.email, body.code):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid or expired verification code. Please request a new one.",
        )
    return {"message": "Email verified successfully"}
