"""
Tourism News router  —  GET /news/tourism
==========================================
Scrapes the SLTDA (Sri Lanka Tourism Development Authority) website and
returns up to 10 recent tourism news items.

Results are cached in-process for 30 minutes so the site is not hammered
on every home-screen load.

Source: https://www.sltda.gov.lk/en/tourism-news
HTML structure (verified May 2026):
  <div class="row no-gutters">
    <h1 class="tourist-news-topic">TITLE</h1>   <!-- was "head-topic" before 2026 -->
    <h5 class="news-date">DATE</h5>
    <div class="col-lg-8 col-md-12 news-img"><img class="w-100" src="IMAGE" /></div>
    <p class="page-para">SUMMARY</p>
    <div class="news-read-btn"><a href="ARTICLE_URL">Read More</a></div>  <!-- optional -->
  </div>
"""
from __future__ import annotations

import logging
import time
from datetime import datetime

import httpx
from bs4 import BeautifulSoup
from fastapi import APIRouter, HTTPException
from pydantic import BaseModel

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/news", tags=["news"])

_BASE_URL = "https://www.sltda.gov.lk"
_NEWS_URL = f"{_BASE_URL}/en/tourism-news"
_CACHE_TTL = 1800  # 30 minutes
_MAX_ITEMS = 10

_HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        "AppleWebKit/537.36 (KHTML, like Gecko) "
        "Chrome/124.0.0.0 Safari/537.36"
    ),
    "Accept-Language": "en-US,en;q=0.9",
}

# ── In-process cache ──────────────────────────────────────────────────────────

_cache: dict = {"items": None, "scraped_at": "", "ts": 0.0}


# ── Pydantic models ───────────────────────────────────────────────────────────

class NewsItem(BaseModel):
    title: str
    date: str
    summary: str
    image_url: str
    source_url: str


class NewsResponse(BaseModel):
    items: list[NewsItem]
    scraped_at: str
    cached: bool


# ── Scraping helpers ──────────────────────────────────────────────────────────

def _abs(href: str) -> str:
    if not href or href == "#":
        return ""
    return href if href.startswith("http") else _BASE_URL + href


async def _get_archive_urls(client: httpx.AsyncClient) -> list[str]:
    r = await client.get(_NEWS_URL, headers=_HEADERS, timeout=15)
    r.raise_for_status()
    soup = BeautifulSoup(r.text, "html.parser")
    urls: list[str] = []
    seen: set[str] = set()
    for a in soup.find_all("a", href=True):
        href = a["href"]
        if "tourism-news-archive" in href:
            full = _abs(href)
            if full and full not in seen:
                seen.add(full)
                urls.append(full)
    return urls


async def _scrape_page(client: httpx.AsyncClient, url: str) -> list[dict]:
    try:
        r = await client.get(url, headers=_HEADERS, timeout=15)
        r.raise_for_status()
    except Exception as exc:
        logger.warning("Failed to fetch news page %s: %s", url, exc)
        return []

    soup = BeautifulSoup(r.text, "html.parser")
    items: list[dict] = []

    for card in soup.find_all("div", class_="row"):
        # Support both old class name (head-topic) and new name (tourist-news-topic)
        title_tag = card.find("h1", class_="tourist-news-topic") or card.find("h1", class_="head-topic")
        if not title_tag:
            continue
        title = title_tag.get_text(strip=True)
        if not title or title.lower() == "old news":
            continue

        date_tag = card.find("h5", class_="news-date")
        date = date_tag.get_text(strip=True) if date_tag else ""

        para = card.find("p", class_="page-para")
        summary = para.get_text(strip=True) if para else ""

        img_div = card.find("div", class_="news-img")
        img_tag = img_div.find("img") if img_div else card.find("img", class_="w-100")
        image = _abs(img_tag.get("src", "")) if img_tag else ""

        # Use "Read More" link as source URL when available
        read_more_div = card.find("div", class_="news-read-btn")
        source = url
        if read_more_div:
            a_tag = read_more_div.find("a", href=True)
            if a_tag and a_tag["href"] not in ("#", ""):
                source = _abs(a_tag["href"])

        items.append({
            "title":      title,
            "date":       date,
            "summary":    summary,
            "image_url":  image,
            "source_url": source,
        })

    return items


async def _scrape_all() -> list[dict]:
    async with httpx.AsyncClient() as client:
        archive_urls = await _get_archive_urls(client)

        all_items: list[dict] = []
        # Main page may carry the most recent item before archive categorisation
        all_items.extend(await _scrape_page(client, _NEWS_URL))

        for url in archive_urls:
            all_items.extend(await _scrape_page(client, url))

    # Deduplicate by title, preserve order
    seen: set[str] = set()
    unique: list[dict] = []
    for item in all_items:
        if item["title"] not in seen:
            seen.add(item["title"])
            unique.append(item)

    return unique[:_MAX_ITEMS]


# ── Endpoint ──────────────────────────────────────────────────────────────────

@router.get("/tourism", response_model=NewsResponse)
async def get_tourism_news() -> NewsResponse:
    """Return up to 10 latest SLTDA tourism news items (30-min cache)."""
    now = time.monotonic()

    if _cache["items"] is not None and (now - _cache["ts"]) < _CACHE_TTL:
        return NewsResponse(
            items=_cache["items"],
            scraped_at=_cache["scraped_at"],
            cached=True,
        )

    try:
        raw = await _scrape_all()
    except Exception as exc:
        logger.error("Tourism news scraping failed: %s", exc, exc_info=True)
        if _cache["items"] is not None:
            # Serve stale cache rather than returning an error
            return NewsResponse(
                items=_cache["items"],
                scraped_at=_cache["scraped_at"],
                cached=True,
            )
        raise HTTPException(status_code=502, detail="Failed to fetch tourism news from SLTDA.")

    scraped_at = datetime.utcnow().strftime("%Y-%m-%dT%H:%M:%SZ")
    items = [NewsItem(**d) for d in raw]

    _cache["items"] = items
    _cache["ts"] = now
    _cache["scraped_at"] = scraped_at

    return NewsResponse(items=items, scraped_at=scraped_at, cached=False)
