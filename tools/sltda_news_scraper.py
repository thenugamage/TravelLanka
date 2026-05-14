#!/usr/bin/env python3
"""
SLTDA Tourism News Scraper
==========================
Press F5 (or run) to fetch the latest tourism news from:
  https://www.sltda.gov.lk/en/tourism-news

Scrapes the archive pages and outputs each news item with:
  title, date, summary, image URL, source page URL

Output:
  - Prints news to the terminal
  - Saves results to  tools/sltda_news.json

Dependencies (install once):
  pip install requests beautifulsoup4

Usage:
  python tools/sltda_news_scraper.py
  python tools/sltda_news_scraper.py --limit 5
  python tools/sltda_news_scraper.py --no-save
"""

import argparse
import json
import sys
from datetime import datetime
from pathlib import Path

try:
    import requests
    from bs4 import BeautifulSoup
except ImportError:
    print("\n  ERROR: Missing dependencies.")
    print("  Run:  pip install requests beautifulsoup4\n")
    sys.exit(1)

# ── Config ────────────────────────────────────────────────────────────────────

BASE_URL    = "https://www.sltda.gov.lk"
NEWS_URL    = f"{BASE_URL}/en/tourism-news"
OUTPUT_FILE = Path(__file__).parent / "sltda_news.json"
TIMEOUT     = 15

HEADERS = {
    "User-Agent": (
        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        "AppleWebKit/537.36 (KHTML, like Gecko) "
        "Chrome/124.0.0.0 Safari/537.36"
    ),
    "Accept-Language": "en-US,en;q=0.9",
}

# ── Helpers ───────────────────────────────────────────────────────────────────

def get(url: str) -> BeautifulSoup:
    r = requests.get(url, headers=HEADERS, timeout=TIMEOUT)
    r.raise_for_status()
    return BeautifulSoup(r.text, "html.parser")


def abs_url(href: str) -> str:
    if not href or href == "#":
        return ""
    return href if href.startswith("http") else BASE_URL + href


# ── Step 1: collect archive page URLs ─────────────────────────────────────────

def get_archive_urls(soup: BeautifulSoup) -> list[str]:
    """Return all /en/tourism-news-archive?... URLs from the sidebar."""
    urls: list[str] = []
    seen: set[str] = set()
    for a in soup.find_all("a", href=True):
        href = a["href"]
        if "tourism-news-archive" in href:
            full = abs_url(href)
            if full and full not in seen:
                seen.add(full)
                urls.append(full)
    return urls


# ── Step 2: scrape news cards from one archive page ───────────────────────────

def scrape_page(url: str) -> list[dict]:
    """
    Parse a single archive/news page.
    HTML structure on sltda.gov.lk:
      <div class="row no-gutters">
        <div class="col-md-12">
          <h1 class="head-topic text-capitalize">TITLE</h1>
          <h5 class="news-date">DATE</h5>
        </div>
        <div class="col-lg-8 col-md-12 news-img">
          <img class="w-100" src="IMAGE_URL" />
        </div>
        <div class="col-lg-11 col-md-12">
          <p class="page-para">SUMMARY</p>
        </div>
      </div>
    """
    soup = get(url)
    items: list[dict] = []

    for card in soup.find_all("div", class_="row"):
        title_tag = card.find("h1", class_="head-topic")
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
        image = abs_url(img_tag.get("src", "")) if img_tag else ""

        items.append({
            "title":      title,
            "date":       date,
            "summary":    summary,
            "image":      image,
            "source_url": url,
        })

    return items


# ── Display ───────────────────────────────────────────────────────────────────

def print_results(items: list[dict]) -> None:
    print()
    for i, item in enumerate(items, 1):
        print(f"  [{i:02d}]  {item['title']}")
        if item["date"]:
            print(f"        Date    : {item['date']}")
        if item["summary"]:
            print(f"        Summary : {item['summary'][:120]}")
        if item["image"]:
            print(f"        Image   : {item['image']}")
        if item["source_url"]:
            print(f"        Source  : {item['source_url']}")
        print()


def save_results(items: list[dict]) -> None:
    payload = {
        "scraped_at": datetime.now().isoformat(),
        "source":     NEWS_URL,
        "count":      len(items),
        "news":       items,
    }
    OUTPUT_FILE.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    print(f"  Saved  ->  {OUTPUT_FILE}")


# ── Entry point ───────────────────────────────────────────────────────────────

def _parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description="Scrape SLTDA tourism news.")
    p.add_argument("--limit",   type=int, default=0,
                   help="Max number of news items to show (0 = all)")
    p.add_argument("--no-save", action="store_true",
                   help="Don't write sltda_news.json")
    return p.parse_args()


if __name__ == "__main__":
    args = _parse_args()

    print("=" * 60)
    print("  SLTDA Tourism News Scraper")
    print("=" * 60)
    print(f"  Source  :  {NEWS_URL}")
    print(f"  Time    :  {datetime.now().strftime('%Y-%m-%d  %H:%M:%S')}")
    print()

    try:
        # 1. Load main news page → get archive URLs
        print("  Loading news index...", end=" ", flush=True)
        main_soup = get(NEWS_URL)
        archive_urls = get_archive_urls(main_soup)
        print(f"found {len(archive_urls)} archive pages")

        # 2. Scrape each archive page
        all_news: list[dict] = []

        # Also scrape the main page itself (may have latest items)
        main_items = scrape_page(NEWS_URL)
        if main_items:
            all_news.extend(main_items)

        for i, url in enumerate(archive_urls, 1):
            label = url.split("?")[-1]
            print(f"  Scraping [{i}/{len(archive_urls)}]  {label}...", end=" ", flush=True)
            try:
                items = scrape_page(url)
                all_news.extend(items)
                print(f"{len(items)} item(s)")
            except Exception as e:
                print(f"SKIP ({e})")

        if not all_news:
            print("\n  No news items found — site layout may have changed.\n")
            sys.exit(1)

        # Deduplicate by title
        seen_titles: set[str] = set()
        unique_news: list[dict] = []
        for item in all_news:
            if item["title"] not in seen_titles:
                seen_titles.add(item["title"])
                unique_news.append(item)

        if args.limit and args.limit < len(unique_news):
            unique_news = unique_news[: args.limit]

        print()
        print(f"  Total unique items: {len(unique_news)}")
        print("-" * 60)
        print_results(unique_news)
        print("-" * 60)

        if not args.no_save:
            save_results(unique_news)

    except requests.exceptions.ConnectionError:
        print("\n  ERROR: Cannot reach sltda.gov.lk — check your internet.\n")
        sys.exit(1)
    except requests.exceptions.HTTPError as e:
        print(f"\n  ERROR: HTTP {e.response.status_code} from server.\n")
        sys.exit(1)
    except Exception as e:
        print(f"\n  ERROR: {e}\n")
        sys.exit(1)

    print()
    print("  Done.  Press F5 to refresh.")
    print()
