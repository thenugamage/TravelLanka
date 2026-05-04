"""add_user_preferences

Revision ID: d1e2f3a4b5c6
Revises: c35052496bd2
Create Date: 2026-05-04 10:00:00.000000

"""
from alembic import op
import sqlalchemy as sa


revision = 'd1e2f3a4b5c6'
down_revision = 'c35052496bd2'
branch_labels = None
depends_on = None


def upgrade():
    op.add_column('users', sa.Column('preferences', sa.JSON(), nullable=True))


def downgrade():
    op.drop_column('users', 'preferences')
