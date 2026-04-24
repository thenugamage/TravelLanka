# app/core/db.py
import os
from pathlib import Path
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker, declarative_base
from dotenv import load_dotenv

# Load .env — works both when running from backend/ and from project root
_ENV_FILE = Path(__file__).resolve().parents[3] / ".env"
load_dotenv(dotenv_path=_ENV_FILE)

# Resolve the SSL cert path to absolute (relative to backend/ folder)
_BACKEND_DIR = Path(__file__).resolve().parents[2]
_RAW_URL = os.getenv(
    "DATABASE_URL",
    "postgresql+psycopg://travellanka:travellanka@db:5432/travellanka",
)

# Replace a relative sslrootcert= with an absolute path so psycopg finds it
if "sslrootcert=" in _RAW_URL and not os.path.isabs(_RAW_URL.split("sslrootcert=")[1].split("&")[0]):
    _cert_name = _RAW_URL.split("sslrootcert=")[1].split("&")[0]
    _abs_cert = str(_BACKEND_DIR / _cert_name)
    _RAW_URL = _RAW_URL.replace(f"sslrootcert={_cert_name}", f"sslrootcert={_abs_cert}")

DATABASE_URL = _RAW_URL

engine = create_engine(DATABASE_URL, pool_pre_ping=True)

SessionLocal = sessionmaker(
    autocommit=False,
    autoflush=False,
    bind=engine
)

Base = declarative_base()


def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()