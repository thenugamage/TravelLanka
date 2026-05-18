"""add bus_schedules table

Revision ID: b1c2d3e4f5a6
Revises: f0a1b2c3d4e5
Create Date: 2026-05-18 00:00:00.000000

"""
from alembic import op
import sqlalchemy as sa

revision = 'b1c2d3e4f5a6'
down_revision = 'f0a1b2c3d4e5'
branch_labels = None
depends_on = None


def upgrade() -> None:
    op.create_table(
        'bus_schedules',
        sa.Column('id', sa.Integer(), primary_key=True, index=True),
        sa.Column('route_no', sa.String(30), nullable=False),
        sa.Column('route_name', sa.String(150), nullable=False),
        sa.Column('from_city', sa.String(100), nullable=False, index=True),
        sa.Column('to_city', sa.String(100), nullable=False, index=True),
        sa.Column('departure_time', sa.String(5), nullable=False),
        sa.Column('arrival_time', sa.String(5), nullable=True),
        sa.Column('duration_hours', sa.Float(), nullable=True),
        sa.Column('service_class', sa.String(50), nullable=True),
        sa.Column('operator', sa.String(100), nullable=True),
        sa.Column('via_stops', sa.Text(), nullable=True),
        sa.Column('day_type', sa.String(20), nullable=False, server_default='all'),
    )


def downgrade() -> None:
    op.drop_table('bus_schedules')
