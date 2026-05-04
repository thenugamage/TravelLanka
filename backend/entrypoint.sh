#!/bin/bash
# entrypoint.sh — wait for PostgreSQL (RDS), run migrations, then start the API

set -e

if [ -z "$DATABASE_URL" ]; then
  echo "❌ DATABASE_URL is not set. Check your .env file."
  exit 1
fi

echo "⏳ Waiting for PostgreSQL to be ready..."
until python -c "
import os, psycopg, sys
url = os.environ['DATABASE_URL'].replace('postgresql+psycopg://', 'postgresql://')
try:
    conn = psycopg.connect(url)
    conn.close()
    sys.exit(0)
except Exception as e:
    print(f'  {e}', flush=True)
    sys.exit(1)
"; do
  echo "  PostgreSQL not ready, retrying in 2s..."
  sleep 2
done

echo "✅ PostgreSQL is ready."
echo "🔄 Running Alembic migrations..."
alembic upgrade head

echo "🚀 Starting FastAPI..."
exec uvicorn app.main:app --host=0.0.0.0 --port=8000
