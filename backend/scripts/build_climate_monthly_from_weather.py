from __future__ import annotations

import os
import pandas as pd

IN_PATH = os.getenv(
    "IN_PATH",
    "data/processed/climate_weather/master_weather_daily.parquet"
)
OUT_PATH = os.getenv(
    "OUT_PATH",
    "data/processed/climate_weather/master_climate_monthly.parquet"
)

def main():
    df = pd.read_parquet(IN_PATH)

    # date -> datetime
    df["date"] = pd.to_datetime(df["date"], errors="coerce")

    # prefer city; fallback to location_id string
    df["place_key"] = df["city"].fillna(df["location_id"].astype(str))

    df["year"] = df["date"].dt.year
    df["month"] = df["date"].dt.month

    # monthly aggregation
    agg = df.groupby(["place_key", "city", "location_id", "year", "month"], dropna=False).agg(
        avg_temp_mean_c=("temp_mean_c", "mean"),
        avg_temp_max_c=("temp_max_c", "mean"),
        avg_temp_min_c=("temp_min_c", "mean"),
        total_precip_mm=("precip_sum_mm", "sum"),
        total_rain_mm=("rain_sum_mm", "sum"),
        avg_wind_max_kph=("wind_speed_max_kph", "mean"),
        days_available=("date", "nunique"),
        lat=("lat", "first"),
        lng=("lng", "first"),
        elevation=("elevation", "first"),
        sources=("source_file", lambda s: ",".join(sorted(set(s.dropna().astype(str)))))
    ).reset_index()

    agg.to_parquet(OUT_PATH, index=False)
    print(f"✅ master_climate_monthly -> {OUT_PATH} ({len(agg)} rows)")

if __name__ == "__main__":
    main()