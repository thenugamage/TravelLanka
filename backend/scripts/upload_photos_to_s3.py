"""
upload_photos_to_s3.py
──────────────────────
Downloads every Google Places photo URL stored in the DB and uploads
it to the S3 bucket, then updates the DB record with the permanent S3 URL.

Folder structure in S3:
    travel-lanka-images/
        destinations/   → destination hero images
        hotels/         → hotel photos
        attractions/    → attraction photos

Run inside Docker (after rebuild with boto3):
    docker exec travellanka_api python scripts/upload_photos_to_s3.py

Run locally:
    python scripts/upload_photos_to_s3.py
"""

import io
import os
import sys
import time
import logging
import urllib.request
import urllib.error

import boto3
from botocore.exceptions import BotoCoreError, ClientError
from sqlalchemy import create_engine, text

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s  %(levelname)-7s %(message)s",
    datefmt="%H:%M:%S",
)
log = logging.getLogger(__name__)

# ── Config ─────────────────────────────────────────────────────────────────────

DATABASE_URL = os.getenv(
    "DATABASE_URL",
    "postgresql+psycopg://travellanka:travellanka@db:5432/travellanka",
)
AWS_ACCESS_KEY_ID     = os.getenv("AWS_ACCESS_KEY_ID", "")
AWS_SECRET_ACCESS_KEY = os.getenv("AWS_SECRET_ACCESS_KEY", "")
S3_BUCKET             = os.getenv("AWS_S3_BUCKET", "travel-lanka-images")
S3_REGION             = os.getenv("AWS_S3_REGION", "ap-south-1")

if not AWS_ACCESS_KEY_ID or not AWS_SECRET_ACCESS_KEY:
    log.error("AWS credentials not set. Aborting.")
    sys.exit(1)

# Public base URL for S3 objects
S3_BASE_URL = f"https://{S3_BUCKET}.s3.{S3_REGION}.amazonaws.com"

# Delay between downloads to be polite to Google servers
DOWNLOAD_DELAY = 0.2


# ── S3 client ──────────────────────────────────────────────────────────────────

s3 = boto3.client(
    "s3",
    region_name=S3_REGION,
    aws_access_key_id=AWS_ACCESS_KEY_ID,
    aws_secret_access_key=AWS_SECRET_ACCESS_KEY,
    endpoint_url=f"https://s3.{S3_REGION}.amazonaws.com",
)


# ── Helpers ────────────────────────────────────────────────────────────────────

def is_google_url(url: str) -> bool:
    """Returns True if this is still a Google proxy URL (not yet on S3)."""
    return url and "googleapis.com" in url


def download_image(url: str) -> bytes | None:
    """Download image bytes from a URL. Returns None on failure."""
    try:
        req = urllib.request.Request(
            url,
            headers={"User-Agent": "TravelLanka/1.0 (+https://travellanka.com)"},
        )
        with urllib.request.urlopen(req, timeout=15) as resp:
            return resp.read()
    except urllib.error.URLError as e:
        log.warning(f"  Download failed: {e}")
        return None


def upload_to_s3(image_bytes: bytes, s3_key: str, content_type: str = "image/jpeg") -> str | None:
    """Upload bytes to S3 and return the public URL. Returns None on failure."""
    try:
        s3.put_object(
            Bucket=S3_BUCKET,
            Key=s3_key,
            Body=image_bytes,
            ContentType=content_type,
            CacheControl="max-age=31536000",   # 1 year browser cache
        )
        return f"{S3_BASE_URL}/{s3_key}"
    except (BotoCoreError, ClientError) as e:
        log.warning(f"  S3 upload failed for {s3_key}: {e}")
        return None


def make_s3_key(folder: str, record_id: int, name: str) -> str:
    """Build a clean S3 key like: destinations/1-colombo.jpg"""
    safe_name = name.lower().replace(" ", "-").replace("/", "-")[:40]
    return f"{folder}/{record_id}-{safe_name}.jpg"


# ── Per-table upload functions ─────────────────────────────────────────────────

def upload_destinations(conn) -> int:
    rows = conn.execute(
        text("SELECT id, name, photo_url FROM destinations WHERE photo_url IS NOT NULL ORDER BY id")
    ).fetchall()

    uploaded = 0
    for row_id, name, url in rows:
        if not is_google_url(url):
            log.info(f"  [SKIP] Destination {name} already on S3")
            continue

        log.info(f"  Uploading destination photo: {name}")
        image_bytes = download_image(url)
        time.sleep(DOWNLOAD_DELAY)

        if not image_bytes:
            continue

        s3_key = make_s3_key("destinations", row_id, name)
        s3_url = upload_to_s3(image_bytes, s3_key)

        if s3_url:
            conn.execute(
                text("UPDATE destinations SET photo_url = :url WHERE id = :id"),
                {"url": s3_url, "id": row_id},
            )
            log.info(f"    ✅ {name} → {s3_key}")
            uploaded += 1

    return uploaded


def upload_hotels(conn) -> int:
    rows = conn.execute(
        text("SELECT id, name, photo_url FROM hotels WHERE photo_url IS NOT NULL ORDER BY id")
    ).fetchall()

    uploaded = 0
    for row_id, name, url in rows:
        if not is_google_url(url):
            log.info(f"  [SKIP] Hotel {name} already on S3")
            continue

        log.info(f"  Uploading hotel photo: {name}")
        image_bytes = download_image(url)
        time.sleep(DOWNLOAD_DELAY)

        if not image_bytes:
            continue

        s3_key = make_s3_key("hotels", row_id, name)
        s3_url = upload_to_s3(image_bytes, s3_key)

        if s3_url:
            conn.execute(
                text("UPDATE hotels SET photo_url = :url WHERE id = :id"),
                {"url": s3_url, "id": row_id},
            )
            log.info(f"    ✅ {name} → {s3_key}")
            uploaded += 1

    return uploaded


def upload_attractions(conn) -> int:
    rows = conn.execute(
        text("SELECT id, name, photo_url FROM attractions WHERE photo_url IS NOT NULL ORDER BY id")
    ).fetchall()

    uploaded = 0
    for row_id, name, url in rows:
        if not is_google_url(url):
            log.info(f"  [SKIP] Attraction {name} already on S3")
            continue

        log.info(f"  Uploading attraction photo: {name}")
        image_bytes = download_image(url)
        time.sleep(DOWNLOAD_DELAY)

        if not image_bytes:
            continue

        s3_key = make_s3_key("attractions", row_id, name)
        s3_url = upload_to_s3(image_bytes, s3_key)

        if s3_url:
            conn.execute(
                text("UPDATE attractions SET photo_url = :url WHERE id = :id"),
                {"url": s3_url, "id": row_id},
            )
            log.info(f"    ✅ {name} → {s3_key}")
            uploaded += 1

    return uploaded


# ── Main ───────────────────────────────────────────────────────────────────────

def main():
    log.info("=" * 60)
    log.info("TravelLanka — S3 Photo Upload Script")
    log.info(f"Bucket : {S3_BUCKET}  ({S3_REGION})")
    log.info("=" * 60)

    # Verify S3 connectivity first
    try:
        s3.head_bucket(Bucket=S3_BUCKET)
        log.info(f"✅ S3 bucket '{S3_BUCKET}' is accessible")
    except ClientError as e:
        log.error(f"Cannot access bucket '{S3_BUCKET}': {e}")
        sys.exit(1)

    engine = create_engine(DATABASE_URL)

    with engine.begin() as conn:
        log.info("\n── Destinations ─────────────────────────────────────────")
        d_count = upload_destinations(conn)

        log.info("\n── Hotels ───────────────────────────────────────────────")
        h_count = upload_hotels(conn)

        log.info("\n── Attractions ──────────────────────────────────────────")
        a_count = upload_attractions(conn)

    log.info("\n" + "=" * 60)
    log.info("Upload complete!")
    log.info(f"  Destination photos uploaded : {d_count}")
    log.info(f"  Hotel photos uploaded       : {h_count}")
    log.info(f"  Attraction photos uploaded  : {a_count}")
    log.info(f"  Total                       : {d_count + h_count + a_count}")
    log.info("=" * 60)
    log.info(f"All images are now at: {S3_BASE_URL}/...")


if __name__ == "__main__":
    main()
