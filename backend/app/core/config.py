import os
from dotenv import load_dotenv

load_dotenv()  # allow local .env

OPENAI_API_KEY = os.getenv("OPENAI_API_KEY", "").strip()
OPENAI_MODEL = os.getenv("OPENAI_MODEL", "gpt-4o-mini").strip()  # structured outputs supported :contentReference[oaicite:1]{index=1}