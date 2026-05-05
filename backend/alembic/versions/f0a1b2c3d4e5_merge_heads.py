"""merge heads

Revision ID: f0a1b2c3d4e5
Revises: d1e2f3a4b5c6, e7f8a9b0c1d2
Create Date: 2026-05-05 00:00:00.000000

"""
from alembic import op
import sqlalchemy as sa

revision = 'f0a1b2c3d4e5'
down_revision = ('d1e2f3a4b5c6', 'e7f8a9b0c1d2')
branch_labels = None
depends_on = None


def upgrade() -> None:
    pass


def downgrade() -> None:
    pass
