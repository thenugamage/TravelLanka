"""add user_id to itinerary_plans

Revision ID: e7f8a9b0c1d2
Revises: c35052496bd2
Create Date: 2026-04-29 12:00:00.000000

"""
from alembic import op
import sqlalchemy as sa

revision = 'e7f8a9b0c1d2'
down_revision = 'c35052496bd2'
branch_labels = None
depends_on = None


def upgrade():
    op.add_column(
        'itinerary_plans',
        sa.Column('user_id', sa.Integer(), nullable=True),
    )
    op.create_index('ix_itinerary_plans_user_id', 'itinerary_plans', ['user_id'])
    op.create_foreign_key(
        'fk_itinerary_plans_user_id',
        'itinerary_plans', 'users',
        ['user_id'], ['id'],
        ondelete='SET NULL',
    )


def downgrade():
    op.drop_constraint('fk_itinerary_plans_user_id', 'itinerary_plans', type_='foreignkey')
    op.drop_index('ix_itinerary_plans_user_id', table_name='itinerary_plans')
    op.drop_column('itinerary_plans', 'user_id')
