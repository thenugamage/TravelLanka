import json
import threading
from pathlib import Path
from typing import Optional

import uvicorn
from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import HTMLResponse
from pydantic import BaseModel

app = FastAPI(title="StayEasy Hotel API", version="2.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

# ---------------------------------------------------------------------------
# Data store — hotels.json is the single source of truth
# ---------------------------------------------------------------------------

DATA_FILE = Path(__file__).parent / "hotels.json"
_lock = threading.Lock()  # guards concurrent file access


def _load() -> list[dict]:
    """Read hotels fresh from disk on every call — no stale in-memory cache."""
    with _lock:
        return json.loads(DATA_FILE.read_text(encoding="utf-8"))


def _save(hotels: list[dict]) -> None:
    """Persist the current hotel list back to disk."""
    with _lock:
        DATA_FILE.write_text(
            json.dumps(hotels, indent=2, ensure_ascii=False),
            encoding="utf-8",
        )


# ---------------------------------------------------------------------------
# Request / response models
# ---------------------------------------------------------------------------

class HotelUpdate(BaseModel):
    """All fields optional — only supplied fields are updated (PATCH semantics)."""
    name: Optional[str] = None
    type: Optional[str] = None
    price_per_night_lkr: Optional[float] = None
    rating: Optional[float] = None
    lat: Optional[float] = None
    lng: Optional[float] = None
    photo_url: Optional[str] = None
    amenities: Optional[list[str]] = None


class NewHotel(BaseModel):
    id: str
    destination: str
    name: str
    type: str
    price_per_night_lkr: float
    rating: float
    lat: Optional[float] = None
    lng: Optional[float] = None
    photo_url: Optional[str] = None
    amenities: list[str] = []


# ---------------------------------------------------------------------------
# Read endpoints
# ---------------------------------------------------------------------------

@app.get("/health")
def health():
    return {"status": "ok", "service": "StayEasy Hotel API", "version": "2.0.0"}


@app.get("/destinations")
def get_destinations():
    """All destination names currently in hotels.json."""
    hotels = _load()
    names = sorted({h.get("destination", "") for h in hotels if h.get("destination")})
    return {"destinations": names}


@app.get("/hotels")
def get_hotels(
    destination: Optional[str] = Query(None, description="e.g. Kandy"),
    type: Optional[str] = Query(None, description="budget | mid-range | luxury"),
):
    """
    Returns hotel listings read fresh from hotels.json on every request.
    Any price or data change made via PUT/POST is immediately visible here.
    """
    hotels = _load()

    if destination:
        key = destination.strip().lower()
        hotels = [h for h in hotels if h.get("destination", "").lower() == key]

    if type:
        t = type.strip().lower()
        hotels = [h for h in hotels if h.get("type", "").lower() == t]

    return {"count": len(hotels), "hotels": hotels}


@app.get("/hotels/{hotel_id}")
def get_hotel(hotel_id: str):
    """Single hotel by ID, read fresh from hotels.json."""
    for h in _load():
        if h["id"] == hotel_id:
            return h
    raise HTTPException(status_code=404, detail=f"Hotel '{hotel_id}' not found.")


# ---------------------------------------------------------------------------
# Write endpoints (simulate admin / partner updates)
# ---------------------------------------------------------------------------

@app.put("/hotels/{hotel_id}")
def update_hotel(hotel_id: str, updates: HotelUpdate):
    """
    Update a hotel's fields (e.g. change price_per_night_lkr).
    Written to hotels.json immediately — the next GET returns the new value.
    """
    hotels = _load()
    for i, h in enumerate(hotels):
        if h["id"] == hotel_id:
            patch = updates.model_dump(exclude_none=True)
            hotels[i] = {**h, **patch}
            _save(hotels)
            return {"message": "Hotel updated.", "hotel": hotels[i]}
    raise HTTPException(status_code=404, detail=f"Hotel '{hotel_id}' not found.")


@app.post("/hotels", status_code=201)
def add_hotel(hotel: NewHotel):
    """
    Add a new hotel to hotels.json.
    Returns 409 if the ID already exists.
    """
    hotels = _load()
    if any(h["id"] == hotel.id for h in hotels):
        raise HTTPException(status_code=409, detail=f"Hotel ID '{hotel.id}' already exists.")
    new_entry = hotel.model_dump()
    hotels.append(new_entry)
    _save(hotels)
    return {"message": "Hotel added.", "hotel": new_entry}


@app.delete("/hotels/{hotel_id}")
def delete_hotel(hotel_id: str):
    """Remove a hotel from hotels.json."""
    hotels = _load()
    filtered = [h for h in hotels if h["id"] != hotel_id]
    if len(filtered) == len(hotels):
        raise HTTPException(status_code=404, detail=f"Hotel '{hotel_id}' not found.")
    _save(filtered)
    return {"message": f"Hotel '{hotel_id}' deleted."}


@app.get("/privacy-policy", response_class=HTMLResponse)
def privacy_policy():
    return """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Privacy Policy – StayEasy</title>
<style>
  body { font-family: Arial, sans-serif; max-width: 800px; margin: 40px auto; padding: 0 20px; color: #333; line-height: 1.7; }
  h1 { color: #1a1a2e; } h2 { color: #16213e; margin-top: 2em; }
  a { color: #0f3460; } footer { margin-top: 3em; font-size: 0.85em; color: #777; }
</style>
</head>
<body>
<h1>Privacy Policy</h1>
<p><strong>Effective date:</strong> 8 May 2026</p>
<p>StayEasy ("we", "us", or "our") operates the StayEasy hotel-search application and API (the "Service"). This page explains what information we collect, how we use it, and your rights.</p>

<h2>1. Information We Collect</h2>
<p><strong>Google Account data.</strong> When you sign in with Google, we receive your name, email address, and profile picture as provided by Google OAuth. We use this solely to authenticate your session.</p>
<p><strong>Usage data.</strong> We may log API requests (endpoint, timestamp, HTTP status) for debugging and performance monitoring. No personally identifiable information is stored in these logs beyond what Google provides at sign-in.</p>
<p><strong>Device data.</strong> Standard server logs may include your IP address and user-agent string.</p>

<h2>2. How We Use Your Information</h2>
<ul>
  <li>Authenticate and maintain your session.</li>
  <li>Provide hotel search and booking assistance features.</li>
  <li>Diagnose errors and improve the Service.</li>
</ul>
<p>We do <strong>not</strong> sell, rent, or share your personal information with third parties for marketing purposes.</p>

<h2>3. Data Retention</h2>
<p>Session data is discarded when you sign out. Server logs are retained for up to 30 days and then deleted.</p>

<h2>4. Third-Party Services</h2>
<p>We use Google OAuth for authentication. Google's own <a href="https://policies.google.com/privacy" target="_blank">Privacy Policy</a> governs the data Google collects.</p>

<h2>5. Security</h2>
<p>We implement industry-standard measures to protect your information. No method of transmission over the internet is 100% secure; we cannot guarantee absolute security.</p>

<h2>6. Children's Privacy</h2>
<p>The Service is not directed to children under 13. We do not knowingly collect personal information from children under 13.</p>

<h2>7. Changes to This Policy</h2>
<p>We may update this Privacy Policy from time to time. We will post the new policy on this page with an updated effective date.</p>

<h2>8. Contact Us</h2>
<p>If you have questions about this Privacy Policy, please contact us at <a href="mailto:thenugamage123@gmail.com">thenugamage123@gmail.com</a>.</p>

<footer>&copy; 2026 StayEasy. All rights reserved.</footer>
</body>
</html>"""


@app.get("/terms-of-service", response_class=HTMLResponse)
def terms_of_service():
    return """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Terms of Service – StayEasy</title>
<style>
  body { font-family: Arial, sans-serif; max-width: 800px; margin: 40px auto; padding: 0 20px; color: #333; line-height: 1.7; }
  h1 { color: #1a1a2e; } h2 { color: #16213e; margin-top: 2em; }
  a { color: #0f3460; } footer { margin-top: 3em; font-size: 0.85em; color: #777; }
</style>
</head>
<body>
<h1>Terms of Service</h1>
<p><strong>Effective date:</strong> 8 May 2026</p>
<p>Please read these Terms of Service ("Terms") carefully before using the StayEasy application and API (the "Service") operated by StayEasy ("we", "us", or "our").</p>

<h2>1. Acceptance of Terms</h2>
<p>By accessing or using the Service, you agree to be bound by these Terms. If you disagree with any part of the Terms, you may not access the Service.</p>

<h2>2. Description of Service</h2>
<p>StayEasy provides a hotel-search and discovery API for Sri Lankan destinations. The Service allows users to browse hotel listings, filter by destination and category, and access hotel details.</p>

<h2>3. User Accounts</h2>
<p>Access to certain features requires authentication via Google OAuth. You are responsible for maintaining the confidentiality of your account and for all activities that occur under your account.</p>

<h2>4. Acceptable Use</h2>
<p>You agree not to:</p>
<ul>
  <li>Use the Service for any unlawful purpose.</li>
  <li>Attempt to gain unauthorised access to any part of the Service or its infrastructure.</li>
  <li>Scrape, crawl, or harvest data from the Service in an automated manner without prior written permission.</li>
  <li>Transmit malicious code or interfere with the integrity of the Service.</li>
</ul>

<h2>5. Intellectual Property</h2>
<p>The Service and its original content, features, and functionality are and will remain the exclusive property of StayEasy. You may not reproduce, distribute, or create derivative works without our express written consent.</p>

<h2>6. Disclaimer of Warranties</h2>
<p>The Service is provided on an "AS IS" and "AS AVAILABLE" basis without warranties of any kind, either express or implied. Hotel prices, availability, and details are provided for informational purposes only and may not reflect real-time data.</p>

<h2>7. Limitation of Liability</h2>
<p>To the fullest extent permitted by law, StayEasy shall not be liable for any indirect, incidental, special, consequential, or punitive damages arising from your use of, or inability to use, the Service.</p>

<h2>8. Termination</h2>
<p>We reserve the right to terminate or suspend access to the Service, without prior notice, for conduct that we believe violates these Terms or is harmful to other users, us, or third parties.</p>

<h2>9. Governing Law</h2>
<p>These Terms are governed by the laws of Sri Lanka, without regard to its conflict of law provisions.</p>

<h2>10. Changes to Terms</h2>
<p>We reserve the right to modify these Terms at any time. We will indicate the new effective date at the top of the page. Continued use of the Service after changes constitutes acceptance of the revised Terms.</p>

<h2>11. Contact Us</h2>
<p>If you have questions about these Terms, please contact us at <a href="mailto:thenugamage123@gmail.com">thenugamage123@gmail.com</a>.</p>

<footer>&copy; 2026 StayEasy. All rights reserved.</footer>
</body>
</html>"""


if __name__ == "__main__":
    uvicorn.run("main:app", host="0.0.0.0", port=8001, reload=True)
