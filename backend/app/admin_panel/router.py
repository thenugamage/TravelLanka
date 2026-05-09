from __future__ import annotations

from pathlib import Path
from typing import Optional

from fastapi import APIRouter, Depends, Form, Request
from fastapi.responses import HTMLResponse, RedirectResponse
from fastapi.templating import Jinja2Templates
from sqlalchemy.orm import Session

from app.core.config import ADMIN_PASSWORD
from app.core.db import get_db
from sqlalchemy import func

from app.models.attraction import Attraction
from app.models.destination import Destination
from app.models.event import Event
from app.models.hotel import Hotel
from app.models.itinerary_plan import ItineraryPlan
from app.models.transport_edge import TransportEdge
from app.models.user import User

router = APIRouter(prefix="/admin", tags=["Admin"])
templates = Jinja2Templates(directory=str(Path(__file__).parent / "templates"))


def _is_admin(request: Request) -> bool:
    return bool(request.session.get("admin_logged_in"))


def _flash(request: Request, msg: str, category: str = "success"):
    request.session["flash"] = {"msg": msg, "category": category}


def _pop_flash(request: Request) -> Optional[dict]:
    return request.session.pop("flash", None)


# ── Auth ──────────────────────────────────────────────────────────────────────

@router.get("/login", response_class=HTMLResponse)
def login_page(request: Request):
    if _is_admin(request):
        return RedirectResponse("/admin/dashboard", status_code=302)
    return templates.TemplateResponse("login.html", {"request": request, "error": None})


@router.post("/login", response_class=HTMLResponse)
def login_submit(request: Request, password: str = Form(...)):
    if password == ADMIN_PASSWORD:
        request.session["admin_logged_in"] = True
        return RedirectResponse("/admin/dashboard", status_code=302)
    return templates.TemplateResponse("login.html", {"request": request, "error": "Incorrect password."})


@router.get("/logout")
def logout(request: Request):
    request.session.clear()
    return RedirectResponse("/admin/login", status_code=302)


@router.get("/", response_class=HTMLResponse)
def root(request: Request):
    return RedirectResponse("/admin/dashboard", status_code=302)


# ── Dashboard ─────────────────────────────────────────────────────────────────

@router.get("/dashboard", response_class=HTMLResponse)
def dashboard(request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    stats = {
        "destinations": db.query(Destination).count(),
        "hotels": db.query(Hotel).count(),
        "attractions": db.query(Attraction).count(),
        "transport_edges": db.query(TransportEdge).count(),
        "events": db.query(Event).count(),
        "users": db.query(User).count(),
        "itineraries": db.query(ItineraryPlan).count(),
    }
    flash = _pop_flash(request)
    return templates.TemplateResponse("dashboard.html", {"request": request, "stats": stats, "flash": flash})


# ── Destinations ──────────────────────────────────────────────────────────────

@router.get("/destinations", response_class=HTMLResponse)
def destinations_list(request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    items = db.query(Destination).order_by(Destination.region, Destination.name).all()
    flash = _pop_flash(request)
    return templates.TemplateResponse("destinations/list.html", {"request": request, "items": items, "flash": flash})


@router.get("/destinations/new", response_class=HTMLResponse)
def destination_new(request: Request):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    return templates.TemplateResponse("destinations/form.html", {"request": request, "item": None, "errors": []})


@router.post("/destinations/create")
def destination_create(
    request: Request,
    db: Session = Depends(get_db),
    name: str = Form(...),
    region: str = Form(...),
    lat: float = Form(...),
    lng: float = Form(...),
    tags: str = Form(""),
    description: Optional[str] = Form(None),
    rating: Optional[float] = Form(None),
    photo_url: Optional[str] = Form(None),
):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    existing = db.query(Destination).filter(Destination.name == name).first()
    if existing:
        return templates.TemplateResponse("destinations/form.html", {
            "request": request, "item": None,
            "errors": [f"Destination '{name}' already exists."],
        })
    db.add(Destination(name=name, region=region, lat=lat, lng=lng, tags=tags,
                       description=description, rating=rating, photo_url=photo_url))
    db.commit()
    _flash(request, f"Destination '{name}' created.")
    return RedirectResponse("/admin/destinations", status_code=302)


@router.get("/destinations/{dest_id}/edit", response_class=HTMLResponse)
def destination_edit(dest_id: int, request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    item = db.query(Destination).get(dest_id)
    if not item:
        return RedirectResponse("/admin/destinations", status_code=302)
    return templates.TemplateResponse("destinations/form.html", {"request": request, "item": item, "errors": []})


@router.post("/destinations/{dest_id}/update")
def destination_update(
    dest_id: int,
    request: Request,
    db: Session = Depends(get_db),
    name: str = Form(...),
    region: str = Form(...),
    lat: float = Form(...),
    lng: float = Form(...),
    tags: str = Form(""),
    description: Optional[str] = Form(None),
    rating: Optional[float] = Form(None),
    photo_url: Optional[str] = Form(None),
):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    item = db.query(Destination).get(dest_id)
    if item:
        item.name = name
        item.region = region
        item.lat = lat
        item.lng = lng
        item.tags = tags
        item.description = description
        item.rating = rating
        item.photo_url = photo_url
        db.commit()
        _flash(request, f"Destination '{name}' updated.")
    return RedirectResponse("/admin/destinations", status_code=302)


@router.post("/destinations/{dest_id}/delete")
def destination_delete(dest_id: int, request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    item = db.query(Destination).get(dest_id)
    if item:
        db.delete(item)
        db.commit()
        _flash(request, f"Destination '{item.name}' deleted.", "warning")
    return RedirectResponse("/admin/destinations", status_code=302)


# ── Hotels ────────────────────────────────────────────────────────────────────

@router.get("/hotels", response_class=HTMLResponse)
def hotels_list(request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    items = db.query(Hotel).join(Destination).order_by(Destination.name, Hotel.name).all()
    destinations = db.query(Destination).order_by(Destination.name).all()
    flash = _pop_flash(request)
    return templates.TemplateResponse("hotels/list.html", {
        "request": request, "items": items, "destinations": destinations, "flash": flash,
    })


@router.get("/hotels/new", response_class=HTMLResponse)
def hotel_new(request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    destinations = db.query(Destination).order_by(Destination.name).all()
    return templates.TemplateResponse("hotels/form.html", {
        "request": request, "item": None, "destinations": destinations, "errors": [],
    })


@router.post("/hotels/create")
def hotel_create(
    request: Request,
    db: Session = Depends(get_db),
    destination_id: int = Form(...),
    name: str = Form(...),
    address: Optional[str] = Form(None),
    rating: Optional[float] = Form(None),
    price_level: Optional[int] = Form(None),
    price_per_night_lkr: Optional[float] = Form(None),
    lat: Optional[float] = Form(None),
    lng: Optional[float] = Form(None),
    website: Optional[str] = Form(None),
    phone: Optional[str] = Form(None),
    photo_url: Optional[str] = Form(None),
):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    db.add(Hotel(destination_id=destination_id, name=name, address=address, rating=rating,
                 price_level=price_level, price_per_night_lkr=price_per_night_lkr,
                 lat=lat, lng=lng, website=website, phone=phone, photo_url=photo_url))
    db.commit()
    _flash(request, f"Hotel '{name}' created.")
    return RedirectResponse("/admin/hotels", status_code=302)


@router.get("/hotels/{hotel_id}/edit", response_class=HTMLResponse)
def hotel_edit(hotel_id: int, request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    item = db.query(Hotel).get(hotel_id)
    destinations = db.query(Destination).order_by(Destination.name).all()
    if not item:
        return RedirectResponse("/admin/hotels", status_code=302)
    return templates.TemplateResponse("hotels/form.html", {
        "request": request, "item": item, "destinations": destinations, "errors": [],
    })


@router.post("/hotels/{hotel_id}/update")
def hotel_update(
    hotel_id: int,
    request: Request,
    db: Session = Depends(get_db),
    destination_id: int = Form(...),
    name: str = Form(...),
    address: Optional[str] = Form(None),
    rating: Optional[float] = Form(None),
    price_level: Optional[int] = Form(None),
    price_per_night_lkr: Optional[float] = Form(None),
    lat: Optional[float] = Form(None),
    lng: Optional[float] = Form(None),
    website: Optional[str] = Form(None),
    phone: Optional[str] = Form(None),
    photo_url: Optional[str] = Form(None),
):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    item = db.query(Hotel).get(hotel_id)
    if item:
        item.destination_id = destination_id
        item.name = name
        item.address = address
        item.rating = rating
        item.price_level = price_level
        item.price_per_night_lkr = price_per_night_lkr
        item.lat = lat
        item.lng = lng
        item.website = website
        item.phone = phone
        item.photo_url = photo_url
        db.commit()
        _flash(request, f"Hotel '{name}' updated.")
    return RedirectResponse("/admin/hotels", status_code=302)


@router.post("/hotels/{hotel_id}/delete")
def hotel_delete(hotel_id: int, request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    item = db.query(Hotel).get(hotel_id)
    if item:
        db.delete(item)
        db.commit()
        _flash(request, f"Hotel '{item.name}' deleted.", "warning")
    return RedirectResponse("/admin/hotels", status_code=302)


# ── Attractions ───────────────────────────────────────────────────────────────

@router.get("/attractions", response_class=HTMLResponse)
def attractions_list(request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    items = db.query(Attraction).join(Destination).order_by(Destination.name, Attraction.name).all()
    destinations = db.query(Destination).order_by(Destination.name).all()
    flash = _pop_flash(request)
    return templates.TemplateResponse("attractions/list.html", {
        "request": request, "items": items, "destinations": destinations, "flash": flash,
    })


@router.get("/attractions/new", response_class=HTMLResponse)
def attraction_new(request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    destinations = db.query(Destination).order_by(Destination.name).all()
    return templates.TemplateResponse("attractions/form.html", {
        "request": request, "item": None, "destinations": destinations, "errors": [],
    })


@router.post("/attractions/create")
def attraction_create(
    request: Request,
    db: Session = Depends(get_db),
    destination_id: int = Form(...),
    name: str = Form(...),
    category: Optional[str] = Form(None),
    description: Optional[str] = Form(None),
    lat: Optional[float] = Form(None),
    lng: Optional[float] = Form(None),
    rating: Optional[float] = Form(None),
    entry_fee_lkr: Optional[float] = Form(None),
    avg_visit_minutes: Optional[int] = Form(None),
):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    db.add(Attraction(destination_id=destination_id, name=name, category=category,
                      description=description, lat=lat, lng=lng, rating=rating,
                      entry_fee_lkr=entry_fee_lkr, avg_visit_minutes=avg_visit_minutes))
    db.commit()
    _flash(request, f"Attraction '{name}' created.")
    return RedirectResponse("/admin/attractions", status_code=302)


@router.get("/attractions/{attr_id}/edit", response_class=HTMLResponse)
def attraction_edit(attr_id: int, request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    item = db.query(Attraction).get(attr_id)
    destinations = db.query(Destination).order_by(Destination.name).all()
    if not item:
        return RedirectResponse("/admin/attractions", status_code=302)
    return templates.TemplateResponse("attractions/form.html", {
        "request": request, "item": item, "destinations": destinations, "errors": [],
    })


@router.post("/attractions/{attr_id}/update")
def attraction_update(
    attr_id: int,
    request: Request,
    db: Session = Depends(get_db),
    destination_id: int = Form(...),
    name: str = Form(...),
    category: Optional[str] = Form(None),
    description: Optional[str] = Form(None),
    lat: Optional[float] = Form(None),
    lng: Optional[float] = Form(None),
    rating: Optional[float] = Form(None),
    entry_fee_lkr: Optional[float] = Form(None),
    avg_visit_minutes: Optional[int] = Form(None),
):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    item = db.query(Attraction).get(attr_id)
    if item:
        item.destination_id = destination_id
        item.name = name
        item.category = category
        item.description = description
        item.lat = lat
        item.lng = lng
        item.rating = rating
        item.entry_fee_lkr = entry_fee_lkr
        item.avg_visit_minutes = avg_visit_minutes
        db.commit()
        _flash(request, f"Attraction '{name}' updated.")
    return RedirectResponse("/admin/attractions", status_code=302)


@router.post("/attractions/{attr_id}/delete")
def attraction_delete(attr_id: int, request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    item = db.query(Attraction).get(attr_id)
    if item:
        db.delete(item)
        db.commit()
        _flash(request, f"Attraction '{item.name}' deleted.", "warning")
    return RedirectResponse("/admin/attractions", status_code=302)


# ── Transport Edges ───────────────────────────────────────────────────────────

@router.get("/transport", response_class=HTMLResponse)
def transport_list(request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    items = (db.query(TransportEdge)
             .join(Destination, TransportEdge.from_destination_id == Destination.id)
             .order_by(Destination.name, TransportEdge.transport_type)
             .all())
    destinations = db.query(Destination).order_by(Destination.name).all()
    flash = _pop_flash(request)
    return templates.TemplateResponse("transport/list.html", {
        "request": request, "items": items, "destinations": destinations, "flash": flash,
    })


@router.post("/transport/create")
def transport_create(
    request: Request,
    db: Session = Depends(get_db),
    from_destination_id: int = Form(...),
    to_destination_id: int = Form(...),
    transport_type: str = Form(...),
    duration_hours: float = Form(...),
    cost_lkr: float = Form(...),
    bidirectional: bool = Form(False),
):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    db.add(TransportEdge(from_destination_id=from_destination_id,
                         to_destination_id=to_destination_id,
                         transport_type=transport_type,
                         duration_hours=duration_hours,
                         cost_lkr=cost_lkr))
    if bidirectional:
        db.add(TransportEdge(from_destination_id=to_destination_id,
                             to_destination_id=from_destination_id,
                             transport_type=transport_type,
                             duration_hours=duration_hours,
                             cost_lkr=cost_lkr))
    db.commit()
    _flash(request, "Transport edge created.")
    return RedirectResponse("/admin/transport", status_code=302)


@router.post("/transport/{edge_id}/delete")
def transport_delete(edge_id: int, request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    item = db.query(TransportEdge).get(edge_id)
    if item:
        db.delete(item)
        db.commit()
        _flash(request, "Transport edge deleted.", "warning")
    return RedirectResponse("/admin/transport", status_code=302)


# ── Events ────────────────────────────────────────────────────────────────────

@router.get("/events", response_class=HTMLResponse)
def events_list(request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    items = db.query(Event).order_by(Event.start_date, Event.name).all()
    destinations = db.query(Destination).order_by(Destination.name).all()
    flash = _pop_flash(request)
    return templates.TemplateResponse("events/list.html", {
        "request": request, "items": items, "destinations": destinations, "flash": flash,
    })


@router.get("/events/new", response_class=HTMLResponse)
def event_new(request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    destinations = db.query(Destination).order_by(Destination.name).all()
    return templates.TemplateResponse("events/form.html", {
        "request": request, "item": None, "destinations": destinations, "errors": [],
    })


@router.post("/events/create")
def event_create(
    request: Request,
    db: Session = Depends(get_db),
    name: str = Form(...),
    event_type: Optional[str] = Form(None),
    destination_id: Optional[int] = Form(None),
    start_date: Optional[str] = Form(None),
    end_date: Optional[str] = Form(None),
    expected_crowd_level: Optional[int] = Form(None),
    notes: Optional[str] = Form(None),
):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    from datetime import date
    db.add(Event(
        name=name,
        event_type=event_type,
        destination_id=destination_id or None,
        start_date=date.fromisoformat(start_date) if start_date else None,
        end_date=date.fromisoformat(end_date) if end_date else None,
        expected_crowd_level=expected_crowd_level,
        notes=notes,
    ))
    db.commit()
    _flash(request, f"Event '{name}' created.")
    return RedirectResponse("/admin/events", status_code=302)


@router.get("/events/{event_id}/edit", response_class=HTMLResponse)
def event_edit(event_id: int, request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    item = db.query(Event).get(event_id)
    destinations = db.query(Destination).order_by(Destination.name).all()
    if not item:
        return RedirectResponse("/admin/events", status_code=302)
    return templates.TemplateResponse("events/form.html", {
        "request": request, "item": item, "destinations": destinations, "errors": [],
    })


@router.post("/events/{event_id}/update")
def event_update(
    event_id: int,
    request: Request,
    db: Session = Depends(get_db),
    name: str = Form(...),
    event_type: Optional[str] = Form(None),
    destination_id: Optional[int] = Form(None),
    start_date: Optional[str] = Form(None),
    end_date: Optional[str] = Form(None),
    expected_crowd_level: Optional[int] = Form(None),
    notes: Optional[str] = Form(None),
):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    from datetime import date
    item = db.query(Event).get(event_id)
    if item:
        item.name = name
        item.event_type = event_type
        item.destination_id = destination_id or None
        item.start_date = date.fromisoformat(start_date) if start_date else None
        item.end_date = date.fromisoformat(end_date) if end_date else None
        item.expected_crowd_level = expected_crowd_level
        item.notes = notes
        db.commit()
        _flash(request, f"Event '{name}' updated.")
    return RedirectResponse("/admin/events", status_code=302)


@router.post("/events/{event_id}/delete")
def event_delete(event_id: int, request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    item = db.query(Event).get(event_id)
    if item:
        db.delete(item)
        db.commit()
        _flash(request, f"Event '{item.name}' deleted.", "warning")
    return RedirectResponse("/admin/events", status_code=302)


# ── Users ─────────────────────────────────────────────────────────────────────

@router.get("/users", response_class=HTMLResponse)
def users_list(request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    users = db.query(User).order_by(User.id).all()
    itinerary_counts = dict(
        db.query(ItineraryPlan.user_id, func.count(ItineraryPlan.id))
        .group_by(ItineraryPlan.user_id)
        .all()
    )
    flash = _pop_flash(request)
    return templates.TemplateResponse("users/list.html", {
        "request": request, "users": users, "itinerary_counts": itinerary_counts, "flash": flash,
    })


@router.post("/users/{user_id}/toggle")
def user_toggle_active(user_id: int, request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    user = db.query(User).get(user_id)
    if user:
        user.is_active = not user.is_active
        db.commit()
        status = "activated" if user.is_active else "deactivated"
        _flash(request, f"User '{user.email}' {status}.", "success" if user.is_active else "warning")
    return RedirectResponse("/admin/users", status_code=302)


@router.post("/users/{user_id}/delete")
def user_delete(user_id: int, request: Request, db: Session = Depends(get_db)):
    if not _is_admin(request):
        return RedirectResponse("/admin/login", status_code=302)
    user = db.query(User).get(user_id)
    if user:
        db.delete(user)
        db.commit()
        _flash(request, f"User '{user.email}' deleted.", "warning")
    return RedirectResponse("/admin/users", status_code=302)
