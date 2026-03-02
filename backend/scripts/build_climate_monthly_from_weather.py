from __future__ import annotations

import os
import pandas as pd

WEATHER_PATH = "data/processed/climate_weather/master_weather_daily.parquet"
OUT_PATH = "data/processed/climate_weather/master_climate_monthly.parquet"


def main():
    df = pd.read_parquet(WEATHER_PATH)

    df = df[df["location_id"].notna()].copy()
    df["location_id"] = pd.to_numeric(df["location_id"], errors="coerce")

    df["date"] = pd.to_datetime(df["date"], errors="coerce")
    df = df[df["date"].notna()].copy()

    df["year"] = df["date"].dt.year
    df["month"] = df["date"].dt.month

    monthly = (
        df.groupby(["location_id", "year", "month"], dropna=False)
        .agg(
            avg_temp_mean_c=("temp_mean_c", "mean"),
            avg_temp_max_c=("temp_max_c", "mean"),
            avg_temp_min_c=("temp_min_c", "mean"),
            total_precip_mm=("precip_sum_mm", "sum"),
            total_rain_mm=("rain_sum_mm", "sum"),
            avg_wind_max_kph=("wind_speed_max_kph", "mean"),
        )
        .reset_index()
    )

    monthly.to_parquet(OUT_PATH, index=False)

    print(f"✅ master_climate_monthly -> {OUT_PATH} ({len(monthly)} rows)")


if __name__ == "__main__":
    main()