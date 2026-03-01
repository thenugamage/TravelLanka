from sqlalchemy import Column, Integer, String, DateTime
from sqlalchemy.dialects.postgresql import JSONB
from sqlalchemy.sql import func
from app.core.db import Base


class RawImport(Base):
    __tablename__ = "raw_imports"

    id = Column(Integer, primary_key=True, index=True)

    source_name = Column(String(120), nullable=False)
    file_name = Column(String(200), nullable=True)
    entity_type = Column(String(50), nullable=True)

    row_json = Column(JSONB, nullable=False)

    status = Column(String(30), nullable=False, default="new")
    error = Column(String(500), nullable=True)

    imported_at = Column(DateTime(timezone=True), server_default=func.now(), nullable=False)