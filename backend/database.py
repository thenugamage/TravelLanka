from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker, declarative_base

# TODO: change <your_password> to the password you set for the 'postgres' user
DATABASE_URL = "postgresql+psycopg2://postgres:admin@localhost:5432/travellanka_db"

engine = create_engine(DATABASE_URL, echo=True)

# Each request to the DB will use this session factory
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)

# Base class for all ORM models
Base = declarative_base()
