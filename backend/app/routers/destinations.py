from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.models.destination import Destination
from app.models.hotel import Hotel
from app.models.attraction import Attraction
from app.schemas.destination import DestinationOut, HotelOut, AttractionOut

router = APIRouter(prefix="/destinations", tags=["destinations"])


@router.get("", response_model=list[DestinationOut])
def list_destinations(db: Session = Depends(get_db)):
    """List all destinations sorted alphabetically."""
    return db.query(Destination).order_by(Destination.name.asc()).all()


@router.get("/{destination_id}", response_model=DestinationOut)
def get_destination(destination_id: int, db: Session = Depends(get_db)):
    """Get a single destination by ID."""
    dest = db.query(Destination).filter(Destination.id == destination_id).first()
    if not dest:
        raise HTTPException(status_code=404, detail="Destination not found")
    return dest


@router.get("/{destination_id}/hotels", response_model=list[HotelOut])
def list_hotels_for_destination(destination_id: int, db: Session = Depends(get_db)):
    """List all hotels for a given destination, sorted by rating descending."""
    dest = db.query(Destination).filter(Destination.id == destination_id).first()
    if not dest:
        raise HTTPException(status_code=404, detail="Destination not found")
    return (
        db.query(Hotel)
        .filter(Hotel.destination_id == destination_id)
        .order_by(Hotel.rating.desc())
        .all()
    )


@router.get("/{destination_id}/attractions", response_model=list[AttractionOut])
def list_attractions_for_destination(destination_id: int, db: Session = Depends(get_db)):
    """List all attractions for a given destination, sorted by rating descending."""
    dest = db.query(Destination).filter(Destination.id == destination_id).first()
    if not dest:
        raise HTTPException(status_code=404, detail="Destination not found")
    return (
        db.query(Attraction)
        .filter(Attraction.destination_id == destination_id)
        .order_by(Attraction.rating.desc())
        .all()
    )