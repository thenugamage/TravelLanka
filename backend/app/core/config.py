import os
from dotenv import load_dotenv

load_dotenv()  # allow local .env

# Gemini Configuration
GEMINI_API_KEY = os.getenv("GEMINI_API_KEY", "").strip()
GEMINI_MODEL = os.getenv("GEMINI_MODEL", "gemini-2.0-flash-lite").strip()

# Google Maps Configuration
GOOGLE_MAP_BACKEND_KEY = os.getenv("GOOGLE_MAP_BACKEND_KEY", "").strip()

# OpenWeather API
OPENWEATHER_API_KEY = os.getenv("OPENWEATHER_API_KEY", "").strip()

# StayEasy Partner API
STAYEASY_API_URL = os.getenv("STAYEASY_API_URL", "").strip()

# JWT Auth Configuration
SECRET_KEY = os.getenv("SECRET_KEY", "changeme-insecure-secret-key").strip()
ALGORITHM = "HS256"
ACCESS_TOKEN_EXPIRE_MINUTES = int(os.getenv("ACCESS_TOKEN_EXPIRE_MINUTES", "10"))  # 10 minutes

# Admin panel
ADMIN_PASSWORD = os.getenv("ADMIN_PASSWORD", "admin123")

# Sri Lanka fuel pricing â€” update via env var when CPC/IOC adjusts pump prices
# Petrol 92 octane (Lanka IOC / CPC), LKR per litre
FUEL_PRICE_LKR_PER_LITRE: float = float(os.getenv("FUEL_PRICE_LKR_PER_LITRE", "317.0"))
FUEL_EFFICIENCY_KM_PER_LITRE: float = float(os.getenv("FUEL_EFFICIENCY_KM_PER_LITRE", "12.0"))

# Per-person daily food budget by accommodation tier (LKR/person/day)
FOOD_BUDGET_BUDGET_LKR: float = float(os.getenv("FOOD_BUDGET_BUDGET_LKR", "1500.0"))
FOOD_BUDGET_MID_LKR: float = float(os.getenv("FOOD_BUDGET_MID_LKR", "2000.0"))
FOOD_BUDGET_LUXURY_LKR: float = float(os.getenv("FOOD_BUDGET_LUXURY_LKR", "3500.0"))

# Vehicle rental daily rates (LKR/day, driver included where noted, fuel extra)
RENTAL_CAR_PER_DAY_LKR: float = float(os.getenv("RENTAL_CAR_PER_DAY_LKR", "9000.0"))
RENTAL_VAN_PER_DAY_LKR: float = float(os.getenv("RENTAL_VAN_PER_DAY_LKR", "14000.0"))
RENTAL_SCOOTER_PER_DAY_LKR: float = float(os.getenv("RENTAL_SCOOTER_PER_DAY_LKR", "2500.0"))
RENTAL_TUK_PER_DAY_LKR: float = float(os.getenv("RENTAL_TUK_PER_DAY_LKR", "4500.0"))
