from __future__ import annotations

import os
import hashlib
from datetime import datetime, timezone
import pandas as pd

RAW_DIR = os.getenv("RAW_DIR", "data/raw/climate_weather")
OUT_DIR = os.getenv("OUT_DIR", "data/processed/climate_weather")

os.makedirs(OUT_DIR, exist_ok=True)

NOW = datetime.now(timezone.utc).isoformat()


def sha256_str(s: str) -> str:
    return hashlib.sha256(s.encode("utf-8", errors="ignore")).hexdigest()


def add_row_hash(df: pd.DataFrame) -> pd.DataFrame:
    df = df.copy()
    row_str = df.astype(str).fillna("").agg("|".join, axis=1)
    df["row_hash"] = row_str.map(sha256_str)
    return df


def add_source(df: pd.DataFrame, source_file: str) -> pd.DataFrame:
    df = df.copy()
    df["source_file"] = source_file
    df["ingested_at"] = NOW
    return df


def parse_date_any(series: pd.Series) -> pd.Series:
    return (
        pd.to_datetime(series, errors="coerce", utc=True)
        .dt.tz_convert(None)
        .dt.date
    )


# ------------------ LOCATIONS ------------------

def build_locations():
    path = os.path.join(RAW_DIR, "locationData.csv")
    df = pd.read_csv(path)

    df = df.rename(columns={
        "city_name": "city",
        "latitude": "lat",
        "longitude": "lng",
    })

    df["city"] = df["city"].astype(str).str.strip()

    df = add_source(df, "locationData.csv")
    df = add_row_hash(df)
    df = df.drop_duplicates(subset=["row_hash"], keep="first")

    out = os.path.join(OUT_DIR, "master_locations.parquet")
    df.to_parquet(out, index=False)

    print(f"✅ master_locations -> {out} ({len(df)} rows)")


# ------------------ WEATHER DAILY MASTER ------------------

def build_weather_master():

    # -------- weatherData.csv --------
    w2 = pd.read_csv(os.path.join(RAW_DIR, "weatherData.csv"))

    w2 = w2.rename(columns={
        "date": "date_raw",
        "temperature_2m_mean (°C)": "temp_mean_c",
        "temperature_2m_max (°C)": "temp_max_c",
        "temperature_2m_min (°C)": "temp_min_c",
        "precipitation_sum (mm)": "precip_sum_mm",
        "rain_sum (mm)": "rain_sum_mm",
        "wind_speed_10m_max (km/h)": "wind_speed_max_kph",
    })

    w2["date"] = parse_date_any(w2["date_raw"])
    w2["city"] = None
    w2["lat"] = None
    w2["lng"] = None
    w2["elevation"] = None

    w2 = add_source(w2, "weatherData.csv")

    # -------- SriLanka_Weather_Dataset.csv --------
    w1 = pd.read_csv(os.path.join(RAW_DIR, "SriLanka_Weather_Dataset.csv"))

    w1 = w1.rename(columns={
        "time": "date_raw",
        "temperature_2m_mean": "temp_mean_c",
        "temperature_2m_max": "temp_max_c",
        "temperature_2m_min": "temp_min_c",
        "precipitation_sum": "precip_sum_mm",
        "rain_sum": "rain_sum_mm",
        "windspeed_10m_max": "wind_speed_max_kph",
        "latitude": "lat",
        "longitude": "lng",
        "city": "city",
        "elevation": "elevation",
    })

    w1["date"] = parse_date_any(w1["date_raw"])
    w1["location_id"] = None

    w1 = add_source(w1, "SriLanka_Weather_Dataset.csv")

    # -------- combine --------
    master = pd.concat(
        [df for df in [w2, w1] if not df.empty],
        ignore_index=True,
    )

    master = add_row_hash(master)
    before = len(master)
    master = master.drop_duplicates(subset=["row_hash"], keep="first")

    out = os.path.join(OUT_DIR, "master_weather_daily.parquet")
    master.to_parquet(out, index=False)

    print(f"🧹 dedupe: {before} -> {len(master)}")
    print(f"✅ master_weather_daily -> {out}")


# ------------------ CLIMATE GRID DAILY ------------------

def build_climate_grid_daily():
    df = pd.read_csv(os.path.join(RAW_DIR, "Sri_Lanka_Climate_Data.csv"))
    df["date"] = parse_date_any(df["date"])

    df = add_source(df, "Sri_Lanka_Climate_Data.csv")
    df = add_row_hash(df)
    df = df.drop_duplicates(subset=["row_hash"], keep="first")

    out = os.path.join(OUT_DIR, "master_climate_grid_daily.parquet")
    df.to_parquet(out, index=False)

    print(f"✅ master_climate_grid_daily -> {out}")


# ------------------ PRECIP STATION ------------------

def build_precip_station():
    df = pd.read_csv(os.path.join(RAW_DIR, "precipitation-lka-csv-1.csv"))
    df["date"] = parse_date_any(df["date"])

    df = add_source(df, "precipitation-lka-csv-1.csv")
    df = add_row_hash(df)
    df = df.drop_duplicates(subset=["row_hash"], keep="first")

    out = os.path.join(OUT_DIR, "master_precip_station.parquet")
    df.to_parquet(out, index=False)

    print(f"✅ master_precip_station -> {out}")


def main():
    build_locations()
    build_weather_master()
    build_climate_grid_daily()
    build_precip_station()
    print("🎉 Climate + Weather master build complete.")


if __name__ == "__main__":
    main()