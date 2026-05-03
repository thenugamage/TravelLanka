import os
from dotenv import load_dotenv

load_dotenv()  # allow local .env

# Gemini Configuration
GEMINI_API_KEY = os.getenv("GEMINI_API_KEY", "").strip()
GEMINI_MODEL = os.getenv("GEMINI_MODEL", "gemini-2.0-flash-lite").strip()

# Google Maps Configuration
GOOGLE_MAP_BACKEND_KEY = os.getenv("GOOGLE_MAP_BACKEND_KEY", "").strip()

# StayEasy Partner API
STAYEASY_API_URL = os.getenv("STAYEASY_API_URL", "").strip()

# JWT Auth Configuration
SECRET_KEY = os.getenv("SECRET_KEY", "changeme-insecure-secret-key").strip()
ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_MINUTES = int(os.getenv("ACCESS_TOKEN_EXPIRE_MINUTES", "10"))  # 10 minutes

# Admin panel
ADMIN_PASSWORD = os.getenv("ADMIN_PASSWORD", "admin123")