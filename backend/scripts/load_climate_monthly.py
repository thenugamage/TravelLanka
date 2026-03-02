from __future__ import annotations

import os
import math
import pandas as pd
from sqlalchemy import create_engine, text

DB_URL = os.getenv("DATABASE_URL") or os.getenv("DB_URL")
if not DB_URL:
    raise SystemExit("❌ DATABASE_URL (or DB_URL) not set in container env.")

WEATHER_PATH = "data/processed/climate_weather/master_weather_daily.parquet"
LOCATIONS_PATH = "data/processed/climate_weather/master_locations.parquet"

def haversine_km(lat1, lon1, lat2, lon2) -> float:
    # returns distance in KM
    R = 6371.0
    phi1 = math.radians(lat1); phi2 = math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dlambda = math.radians(lon2 - lon1)
    a = math.sin(dphi / 2) ** 2 + math.cos(phi1) * math.cos(phi2) * math.sin(dlambda / 2) ** 2
    return 2 * R * math.asin(math.sqrt(a))

def main():
    # 1) Read processed weather + locations
    w = pd.read_parquet(WEATHER_PATH)
    loc = pd.read_parquet(LOCATIONS_PATH)

    # weather rows that have location_id (from weatherData.csv)
    w = w[w["location_id"].notna()].copy()
    w["location_id"] = pd.to_numeric(w["location_id"], errors="coerce").astype("Int64")

    w["date"] = pd.to_datetime(w["date"], errors="coerce")
    w = w[w["date"].notna()].copy()
    w["month"] = w["date"].dt.month.astype("Int64")

    # 2) Build a "seasonal profile" per location_id (mean across all years per month)
    monthly_loc = (
        w.groupby(["location_id", "month"], dropna=False)
         .agg(
            avg_temp_c=("temp_mean_c", "mean"),
            rainfall_mm=("precip_sum_mm", "mean"),
         )
         .reset_index()
    )
    monthly_loc["humidity_pct"] = None  # not available in your sources

    # 3) locations dataframe: need location_id, lat, lng
    # locationData.csv has "location_id", "lat", "lng" already in your processed master_locations
    if "location_id" not in loc.columns:
        raise SystemExit("❌ master_locations.parquet missing location_id column.")
    loc["location_id"] = pd.to_numeric(loc["location_id"], errors="coerce").astype("Int64")
    loc = loc[loc["location_id"].notna()].copy()

    # keep only locations that actually have monthly stats
    valid_loc_ids = set(monthly_loc["location_id"].dropna().astype(int).tolist())
    loc = loc[loc["location_id"].astype(int).isin(valid_loc_ids)].copy()

    # 4) Fetch destinations from DB
    engine = create_engine(DB_URL)
    with engine.connect() as conn:
        dest = pd.read_sql(text("SELECT id, name, lat, lng FROM destinations"), conn)

    if dest.empty:
        raise SystemExit("❌ destinations table is empty. Seed destinations first.")

    # 5) Map each destination -> nearest weather location_id (by lat/lng)
    loc_rows = loc[["location_id", "lat", "lng"]].dropna().to_dict("records")

    def nearest_loc_id(dlat, dlng) -> int:
        best_id = None
        best_dist = 10**9
        for r in loc_rows:
            dist = haversine_km(float(dlat), float(dlng), float(r["lat"]), float(r["lng"]))
            if dist < best_dist:
                best_dist = dist
                best_id = int(r["location_id"])
        return best_id

    dest["nearest_location_id"] = dest.apply(lambda r: nearest_loc_id(r["lat"], r["lng"]), axis=1)

    # 6) Build rows to insert: for each destination, copy 12 months from nearest location
    # join monthly_loc by nearest_location_id
    monthly_loc2 = monthly_loc.copy()
    monthly_loc2["location_id_int"] = monthly_loc2["location_id"].astype(int)

    out_rows = []
    for _, d in dest.iterrows():
        lid = int(d["nearest_location_id"])
        sub = monthly_loc2[monthly_loc2["location_id_int"] == lid]
        for _, m in sub.iterrows():
            out_rows.append({
                "destination_id": int(d["id"]),
                "month": int(m["month"]),
                "avg_temp_c": float(m["avg_temp_c"]) if pd.notna(m["avg_temp_c"]) else None,
                "rainfall_mm": float(m["rainfall_mm"]) if pd.notna(m["rainfall_mm"]) else None,
                "humidity_pct": None,
            })

    load = pd.DataFrame(out_rows)
    if load.empty:
        raise SystemExit("❌ No rows prepared for climate_monthly load.")

    # 7) Upsert into climate_monthly using existing unique constraint (destination_id, month)
    with engine.begin() as conn:
        # ensure unique constraint/index exists (safe)
        conn.execute(text("""
            DO $$
            BEGIN
              IF NOT EXISTS (
                SELECT 1 FROM pg_indexes
                WHERE schemaname='public' AND indexname='uq_climate_monthly_dest_month'
              ) THEN
                CREATE UNIQUE INDEX uq_climate_monthly_dest_month
                ON climate_monthly (destination_id, month);
              END IF;
            END $$;
        """))

        # temp load
        conn.execute(text("DROP TABLE IF EXISTS tmp_climate_monthly;"))
        conn.execute(text("CREATE TEMP TABLE tmp_climate_monthly (LIKE climate_monthly INCLUDING DEFAULTS INCLUDING CONSTRAINTS);"))

        load.to_sql("tmp_climate_monthly", conn, if_exists="append", index=False, method="multi", chunksize=2000)

        conn.execute(text("""
            INSERT INTO climate_monthly (destination_id, month, avg_temp_c, rainfall_mm, humidity_pct)
            SELECT destination_id, month, avg_temp_c, rainfall_mm, humidity_pct
            FROM tmp_climate_monthly
            ON CONFLICT (destination_id, month)
            DO UPDATE SET
              avg_temp_c = EXCLUDED.avg_temp_c,
              rainfall_mm = EXCLUDED.rainfall_mm,
              humidity_pct = EXCLUDED.humidity_pct;
        """))

    print(f"✅ climate_monthly upserted rows: {len(load)}")
    print("✅ Done. Each destination got a 12-month seasonal profile from nearest weather location.")

if __name__ == "__main__":
    main()