import os
from dotenv import load_dotenv

load_dotenv()  # allow local .env

# Gemini Configuration
GEMINI_API_KEY = os.getenv("GEMINI_API_KEY", "").strip()
GEMINI_MODEL = os.getenv("GEMINI_MODEL", "gemini-2.0-flash-lite").strip()

# Google Maps Configuration
GOOGLE_MAP_BACKEND_KEY = os.getenv("GOOGLE_MAP_BACKEND_KEY", "").strip()