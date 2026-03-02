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

def norm_city(x) -> str | None:
    if pd.isna(x):
        return None
    s = str(x).strip()
    return s if s else None

def parse_date_any(series: pd.Series) -> pd.Series:
    # handles: 2010-01-01, 1/1/2010, 2022-11-11 00:00:00+00:00, 2010-01-01T00:00:00
    return pd.to_datetime(series, errors="coerce", utc=True).dt.tz_convert(None).dt.date

def build_locations():
    path = os.path.join(RAW_DIR, "locationData.csv")
    df = pd.read_csv(path)

    # canonical naming
    df = df.rename(columns={
        "city_name": "city",
        "latitude": "lat",
        "longitude": "lng",
    })
    df["city"] = df["city"].map(norm_city)

    df = add_source(df, "locationData.csv")
    df = add_row_hash(df)

    # exact dedupe only
    df = df.drop_duplicates(subset=["row_hash"], keep="first")

    out_path = os.path.join(OUT_DIR, "master_locations.parquet")
    df.to_parquet(out_path, index=False)
    print(f"✅ master_locations -> {out_path} ({len(df)} rows)")

def build_weather_master():
    # ---------- weatherData.csv (by location_id) ----------
    w2_path = os.path.join(RAW_DIR, "weatherData.csv")
    w2 = pd.read_csv(w2_path)

    w2 = w2.rename(columns={
        "date": "date_raw",
        "location_id": "location_id",
        "weather_code (wmo code)": "weather_code",
        "temperature_2m_max (°C)": "temp_max_c",
        "temperature_2m_min (°C)": "temp_min_c",
        "temperature_2m_mean (°C)": "temp_mean_c",
        "apparent_temperature_max (°C)": "apparent_temp_max_c",
        "apparent_temperature_min (°C)": "apparent_temp_min_c",
        "apparent_temperature_mean (°C)": "apparent_temp_mean_c",
        "daylight_duration (s)": "daylight_duration_s",
        "sunshine_duration (s)": "sunshine_duration_s",
        "precipitation_sum (mm)": "precip_sum_mm",
        "rain_sum (mm)": "rain_sum_mm",
        "precipitation_hours (h)": "precip_hours_h",
        "wind_speed_10m_max (km/h)": "wind_speed_max_kph",
        "wind_gusts_10m_max (km/h)": "wind_gusts_max_kph",
        "wind_direction_10m_dominant (°)": "wind_dir_dominant_deg",
        "shortwave_radiation_sum (MJ/m²)": "shortwave_radiation_sum_mj_m2",
        "et0_fao_evapotranspiration (mm)": "et0_fao_mm",
        "sunrise": "sunrise",
        "sunset": "sunset",
    })

    w2["date"] = parse_date_any(w2["date_raw"])
    w2["city"] = None
    w2["lat"] = None
    w2["lng"] = None
    w2["elevation"] = None

    w2 = add_source(w2, "weatherData.csv")

    # ---------- SriLanka_Weather_Dataset.csv (by city + lat/lng) ----------
    w1_path = os.path.join(RAW_DIR, "SriLanka_Weather_Dataset.csv")
    w1 = pd.read_csv(w1_path)

    w1 = w1.rename(columns={
        "time": "date_raw",
        "weathercode": "weather_code",
        "temperature_2m_max": "temp_max_c",
        "temperature_2m_min": "temp_min_c",
        "temperature_2m_mean": "temp_mean_c",
        "apparent_temperature_max": "apparent_temp_max_c",
        "apparent_temperature_min": "apparent_temp_min_c",
        "apparent_temperature_mean": "apparent_temp_mean_c",
        "precipitation_sum": "precip_sum_mm",
        "rain_sum": "rain_sum_mm",
        "precipitation_hours": "precip_hours_h",
        "windspeed_10m_max": "wind_speed_max_kph",
        "windgusts_10m_max": "wind_gusts_max_kph",
        "winddirection_10m_dominant": "wind_dir_dominant_deg",
        "shortwave_radiation_sum": "shortwave_radiation_sum_mj_m2",
        "et0_fao_evapotranspiration": "et0_fao_mm",
        "sunrise": "sunrise",
        "sunset": "sunset",
        "latitude": "lat",
        "longitude": "lng",
        "city": "city",
        "elevation": "elevation",
    })

    w1["date"] = parse_date_any(w1["date_raw"])
    w1["city"] = w1["city"].map(norm_city)
    w1["location_id"] = None  # unknown here

    # fields not available in this file
    w1["daylight_duration_s"] = None
    w1["sunshine_duration_s"] = None

    w1 = add_source(w1, "SriLanka_Weather_Dataset.csv")

    # ---------- combine into one canonical dataset ----------
    keep_cols = [
        "location_id", "city", "date",
        "weather_code",
        "temp_max_c", "temp_min_c", "temp_mean_c",
        "apparent_temp_max_c", "apparent_temp_min_c", "apparent_temp_mean_c",
        "daylight_duration_s", "sunshine_duration_s",
        "precip_sum_mm", "rain_sum_mm", "precip_hours_h",
        "wind_speed_max_kph", "wind_gusts_max_kph", "wind_dir_dominant_deg",
        "shortwave_radiation_sum_mj_m2", "et0_fao_mm",
        "sunrise", "sunset",
        "lat", "lng", "elevation",
        "source_file", "ingested_at"
    ]

    w2 = w2[[c for c in keep_cols if c in w2.columns]]
    w1 = w1[[c for c in keep_cols if c in w1.columns]]

    master = pd.concat([w2, w1], ignore_index=True)

    # row hash + exact dedupe only (NO DATA LOSS rule)
    master = add_row_hash(master)
    before = len(master)
    master = master.drop_duplicates(subset=["row_hash"], keep="first")
    print(f"🧹 master_weather_daily exact dedupe: {before} -> {len(master)}")

    out_path = os.path.join(OUT_DIR, "master_weather_daily.parquet")
    master.to_parquet(out_path, index=False)
    print(f"✅ master_weather_daily -> {out_path} ({len(master)} rows)")

def build_climate_grid_daily():
    path = os.path.join(RAW_DIR, "Sri_Lanka_Climate_Data.csv")
    df = pd.read_csv(path)

    df["date"] = pd.to_datetime(df["date"], errors="coerce", utc=True).dt.tz_convert(None).dt.date
    df = add_source(df, "Sri_Lanka_Climate_Data.csv")
    df = add_row_hash(df)

    df = df.drop_duplicates(subset=["row_hash"], keep="first")

    out_path = os.path.join(OUT_DIR, "master_climate_grid_daily.parquet")
    df.to_parquet(out_path, index=False)
    print(f"✅ master_climate_grid_daily -> {out_path} ({len(df)} rows)")

def build_precip_station():
    path = os.path.join(RAW_DIR, "precipitation-lka-csv-1.csv")
    df = pd.read_csv(path)

    df["date"] = pd.to_datetime(df["date"], errors="coerce", utc=True).dt.tz_convert(None).dt.date
    df = add_source(df, "precipitation-lka-csv-1.csv")
    df = add_row_hash(df)

    df = df.drop_duplicates(subset=["row_hash"], keep="first")

    out_path = os.path.join(OUT_DIR, "master_precip_station.parquet")
    df.to_parquet(out_path, index=False)
    print(f"✅ master_precip_station -> {out_path} ({len(df)} rows)")

def main():
    build_locations()
    build_weather_master()
    build_climate_grid_daily()
    build_precip_station()
    print("🎉 Done. Climate + Weather master datasets created.")

if __name__ == "__main__":
    main()