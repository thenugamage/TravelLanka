import os
import pandas as pd
from sqlalchemy import create_engine, text

DATABASE_URL = os.getenv("DATABASE_URL")
engine = create_engine(DATABASE_URL)

# Load locationData
loc = pd.read_csv("data/raw/climate_weather/locationData.csv")

# Normalize city_name for matching
loc["city_key"] = loc["city_name"].astype(str).str.strip().str.lower()

with engine.begin() as conn:
    dests = conn.execute(text("SELECT id, name, lat, lng FROM destinations")).fetchall()

    updated = 0
    no_match = []

    for dest_id, name, lat, lng in dests:
        name_key = str(name).strip().lower()

        # only update placeholders (0,0)
        if float(lat) != 0 or float(lng) != 0:
            continue

        match = loc[loc["city_key"] == name_key]

        if match.empty:
            no_match.append(name)
            continue

        new_lat = float(match.iloc[0]["latitude"])
        new_lng = float(match.iloc[0]["longitude"])

        conn.execute(
            text("UPDATE destinations SET lat=:lat, lng=:lng WHERE id=:id"),
            {"lat": new_lat, "lng": new_lng, "id": dest_id},
        )
        updated += 1

print(f"✅ Updated coordinates for {updated} destinations")
if no_match:
    print("⚠️ No locationData match for:")
    for n in sorted(set(no_match)):
        print(" -", n)