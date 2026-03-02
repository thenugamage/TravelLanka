import pandas as pd
from sqlalchemy import create_engine, text
import os

DATABASE_URL = os.getenv("DATABASE_URL")  # already set in docker-compose
CSV_PATH = "data/processed/reviews_agg_master.csv"

engine = create_engine(DATABASE_URL)

df = pd.read_csv(CSV_PATH)

# Normalize destination names
df["destination_name"] = df["destination_name"].astype(str).str.strip()

with engine.begin() as conn:
    # Build name -> id map from destinations table
    dest_rows = conn.execute(text("SELECT id, name FROM destinations")).fetchall()
    name_to_id = {r[1].strip(): r[0] for r in dest_rows}

    inserted = 0
    skipped = []

    for _, row in df.iterrows():
        name = row["destination_name"]
        dest_id = name_to_id.get(name)

        if not dest_id:
            skipped.append(name)
            continue

        conn.execute(
            text("""
                INSERT INTO reviews_agg (destination_id, review_count, avg_rating, sentiment_score)
                VALUES (:destination_id, :review_count, :avg_rating, NULL)
                ON CONFLICT (destination_id)
                DO UPDATE SET
                    review_count = EXCLUDED.review_count,
                    avg_rating = EXCLUDED.avg_rating
            """),
            {
                "destination_id": int(dest_id),
                "review_count": int(row["review_count"]),
                "avg_rating": float(row["avg_rating"]),
            }
        )
        inserted += 1

print(f"✅ Inserted/Updated: {inserted}")
if skipped:
    print("⚠️ Skipped (no matching destination in DB):")
    for s in skipped:
        print(" -", s)