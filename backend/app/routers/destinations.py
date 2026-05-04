from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.models.destination import Destination
from app.models.hotel import Hotel
from app.models.attraction import Attraction
from app.schemas.destination import DestinationOut, HotelOut, AttractionOut
from app.services.places_service import enrich_all_places, enrich_destination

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


@router.post("/enrich", summary="Enrich all destinations, hotels & attractions from Google Places")
def enrich_places(background_tasks: BackgroundTasks, db: Session = Depends(get_db)):
    """
    Triggers a full Google Places enrichment pass in the background.
    Fetches real photos, ratings, hotels, and attractions for every destination.
    Requires GOOGLE_MAP_BACKEND_KEY to be set in server config.
    """
    background_tasks.add_task(enrich_all_places, db)
    return {"status": "enrichment started in background"}


@router.post("/{destination_id}/enrich", summary="Enrich a single destination from Google Places")
def enrich_one(destination_id: int, db: Session = Depends(get_db)):
    """Immediately enrich one destination (synchronous, for quick testing)."""
    dest = db.query(Destination).filter(Destination.id == destination_id).first()
    if not dest:
        raise HTTPException(status_code=404, detail="Destination not found")
    changed = enrich_destination(dest)
    if changed:
        db.commit()
    return {"destination": dest.name, "updated": changed}