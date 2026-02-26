from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session
from app.core.db import get_db
from app.models.destination import Destination
from app.schemas.destination import DestinationOut
from sqlalchemy import Column, Integer, String, Float
from app.core.db import Base   # ✅ FIXED IMPORT

router = APIRouter(prefix="/destinations", tags=["destinations"])

@router.get("", response_model=list[DestinationOut])
def list_destinations(db: Session = Depends(get_db)):
    return db.query(Destination).order_by(Destination.name.asc()).all()