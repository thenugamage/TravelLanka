#!/bin/bash
# entrypoint.sh — wait for PostgreSQL, run migrations, then start the API

set -e

echo "⏳ Waiting for PostgreSQL to be ready..."
until python -c "
import os, psycopg, sys
try:
    conn = psycopg.connect(os.environ.get('DATABASE_URL', 'postgresql+psycopg://travellanka:travellanka@db:5432/travellanka').replace('postgresql+psycopg://', 'postgresql://'))
    conn.close()
    sys.exit(0)
except Exception as e:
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
