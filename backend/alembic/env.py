import os
from logging.config import fileConfig
from dotenv import load_dotenv

load_dotenv(os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(__file__))), ".env"))

from alembic import context
from sqlalchemy import engine_from_config, pool

from app.core.db import Base  # Base metadata

# Import models so Alembic can "see" tables
from app.models.destination import Destination  # noqa
from app.models.transport_edge import TransportEdge  # noqa
from app.models.itinerary_plan import ItineraryPlan  # noqa

# New production tables
from app.models.hotel import Hotel  # noqa
from app.models.attraction import Attraction  # noqa
from app.models.event import Event  # noqa
from app.models.climate_monthly import ClimateMonthly  # noqa
from app.models.reviews_agg import ReviewsAgg  # noqa
from app.models.raw_import import RawImport  # noqa
from app.models.user import User  # noqa

config = context.config
if config.config_file_name is not None:
    fileConfig(config.config_file_name)

target_metadata = Base.metadata


def get_url() -> str:
    # Use the same DATABASE_URL you already set in docker-compose.yml
    url = os.getenv("DATABASE_URL")
    if not url:
        url = "postgresql+psycopg://travellanka:travellanka@db:5432/travellanka"
    return url


def run_migrations_offline():
    context.configure(
        url=get_url(),
        target_metadata=target_metadata,
        literal_binds=True,
        dialect_opts={"paramstyle": "named"},
        compare_type=True,
    )
    with context.begin_transaction():
        context.run_migrations()


def run_migrations_online():
    configuration = config.get_section(config.config_ini_section) or {}
    configuration["sqlalchemy.url"] = get_url()

    connectable = engine_from_config(
        configuration,
        prefix="sqlalchemy.",
        poolclass=pool.NullPool,
    )

    with connectable.connect() as connection:
        context.configure(
            connection=connection,
            target_metadata=target_metadata,
            compare_type=True,
        )

        with context.begin_transaction():
            context.run_migrations()


if context.is_offline_mode():
    run_migrations_offline()
else:
    run_migrations_online()