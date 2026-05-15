"""
Fuel Prices router  —  GET /fuel/prices
========================================
Scrapes current petrol and diesel prices from the Ceypetco website
and returns structured pricing data for transport cost calculations.

Results are cached in-process for 6 hours. Falls back to last-known
prices if the site is unavailable.

Source: http://www.ceypetco.gov.lk/
"""
from __future__ import annotations

import logging
import re
import time
from datetime import datetime

import httpx
from bs4 import BeautifulSoup
from fastapi import APIRouter
from pydantic import BaseModel

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/fuel", tags=["fuel"])

_CEYPETCO_URL  = "http://www.ceypetco.gov.lk/"
_CACHE_TTL     = 21600  # 6 hours

_HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        "AppleWebKit/537.36 (KHTML, like Gecko) "
        "Chrome/124.0.0.0 Safari/537.36"
    ),
    "Accept-Language": "en-US,en;q=0.9",
}

# ── In-process cache ──────────────────────────────────────────────────────────

_cache: dict = {"data": None, "fetched_at": "", "ts": 0.0}

# ── Fallback prices (LKR/litre, updated May 2026) ────────────────────────────

_FALLBACK: dict[str, float] = {
    "petrol_92":     317.0,
    "petrol_95":     352.0,
    "auto_diesel":   282.0,
    "super_diesel":  300.0,
    "kerosene":      182.0,
}


# ── Pydantic models ───────────────────────────────────────────────────────────

class FuelPriceItem(BaseModel):
    fuel_type: str
    price_lkr: float
    unit: str = "per litre"


class FuelPricesResponse(BaseModel):
    prices: list[FuelPriceItem]
    source: str
    fetched_at: str
    cached: bool
    # Convenience fields for transport calculations
    petrol_lkr_per_litre: float
    diesel_lkr_per_litre: float


# ── Scraping helpers ──────────────────────────────────────────────────────────

def _parse_price(text: str) -> float | None:
    """Extract numeric price from a string like 'Rs. 317.00' or '317'."""
    match = re.search(r"[\d,]+(?:\.\d+)?", text.replace(",", ""))
    if match:
        try:
            return float(match.group().replace(",", ""))
        except ValueError:
            return None
    return None


def _map_fuel_name(raw: str) -> str | None:
    """Normalise Ceypetco fuel names to our standard keys."""
    lower = raw.lower()
    if "92" in lower or ("petrol" in lower and "95" not in lower):
        return "petrol_92"
    if "95" in lower:
        return "petrol_95"
    if "super diesel" in lower or "super" in lower and "diesel" in lower:
        return "super_diesel"
    if "auto diesel" in lower or ("auto" in lower and "diesel" in lower):
        return "auto_diesel"
    if "diesel" in lower:
        return "auto_diesel"
    if "kerosene" in lower:
        return "kerosene"
    return None


async def _scrape_ceypetco() -> dict[str, float]:
    """Attempt to fetch and parse prices from the Ceypetco site."""
    async with httpx.AsyncClient(follow_redirects=True, timeout=12) as client:
        resp = await client.get(_CEYPETCO_URL, headers=_HEADERS)
        resp.raise_for_status()

    soup = BeautifulSoup(resp.text, "html.parser")
    prices: dict[str, float] = {}

    # Strategy 1: look for a <table> with "petrol" or "diesel" cells
    for table in soup.find_all("table"):
        rows = table.find_all("tr")
        for row in rows:
            cells = [td.get_text(strip=True) for td in row.find_all(["td", "th"])]
            if len(cells) < 2:
                continue
            for i, cell in enumerate(cells[:-1]):
                key = _map_fuel_name(cell)
                if key:
                    price = _parse_price(cells[i + 1])
                    if price and 50 < price < 2000:
                        prices[key] = price

    # Strategy 2: look for elements containing price patterns near fuel keywords
    if not prices:
        for elem in soup.find_all(string=re.compile(r"petrol|diesel|kerosene", re.I)):
            parent = elem.parent
            if parent:
                full_text = parent.get_text(" ", strip=True)
                key = _map_fuel_name(full_text)
                if key:
                    price = _parse_price(full_text)
                    if price and 50 < price < 2000:
                        prices[key] = price

    return prices


async def _get_prices() -> tuple[dict[str, float], str]:
    """Return (price_dict, source_label). Falls back to hardcoded if scraping fails."""
    try:
        scraped = await _scrape_ceypetco()
        if scraped:
            merged = {**_FALLBACK, **scraped}  # fill any missing keys from fallback
            return merged, "ceypetco.gov.lk"
    except Exception as exc:
        logger.warning("Ceypetco scraping failed: %s — using fallback prices", exc)

    return _FALLBACK, "fallback (hardcoded May 2026)"


# ── Endpoint ──────────────────────────────────────────────────────────────────

@router.get("/prices", response_model=FuelPricesResponse)
async def get_fuel_prices() -> FuelPricesResponse:
    """Return current petrol and diesel prices in LKR per litre (6-hour cache)."""
    now = time.monotonic()

    if _cache["data"] is not None and (now - _cache["ts"]) < _CACHE_TTL:
        data = _cache["data"]
        return FuelPricesResponse(**data, cached=True)

    price_dict, source = await _get_prices()

    items = [
        FuelPriceItem(fuel_type="Petrol 92 Octane",  price_lkr=price_dict.get("petrol_92",  _FALLBACK["petrol_92"])),
        FuelPriceItem(fuel_type="Petrol 95 Octane",  price_lkr=price_dict.get("petrol_95",  _FALLBACK["petrol_95"])),
        FuelPriceItem(fuel_type="Auto Diesel",        price_lkr=price_dict.get("auto_diesel", _FALLBACK["auto_diesel"])),
        FuelPriceItem(fuel_type="Super Diesel",       price_lkr=price_dict.get("super_diesel",_FALLBACK["super_diesel"])),
    ]

    fetched_at = datetime.utcnow().strftime("%Y-%m-%dT%H:%M:%SZ")
    payload = dict(
        prices=items,
        source=source,
        fetched_at=fetched_at,
        cached=False,
        petrol_lkr_per_litre=price_dict.get("petrol_92", _FALLBACK["petrol_92"]),
        diesel_lkr_per_litre=price_dict.get("auto_diesel", _FALLBACK["auto_diesel"]),
    )

    _cache["data"] = payload
    _cache["ts"]   = now
    _cache["fetched_at"] = fetched_at

    return FuelPricesResponse(**payload)
