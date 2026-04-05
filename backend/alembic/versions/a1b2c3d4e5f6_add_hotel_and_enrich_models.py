"""add hotel table and enrich destination and attraction

Revision ID: a1b2c3d4e5f6
Revises: 9addd05c49e0
Create Date: 2026-04-02 04:00:00.000000

"""
from alembic import op
import sqlalchemy as sa


revision = 'a1b2c3d4e5f6'
down_revision = '9addd05c49e0'
branch_labels = None
depends_on = None


def upgrade():
    # ── 1. Add new columns to destinations ───────────────────────────────────
    # NOTE: google_place_id was not created by the old startup create_all,
    # so we add it fresh here along with the other new enrichment fields.
    op.add_column('destinations', sa.Column('google_place_id', sa.String(length=200), nullable=True))
    op.add_column('destinations', sa.Column('description', sa.Text(), nullable=True))
    op.add_column('destinations', sa.Column('rating', sa.Float(), nullable=True))
    op.add_column('destinations', sa.Column('user_ratings_total', sa.Integer(), nullable=True))
    op.add_column('destinations', sa.Column('photo_url', sa.Text(), nullable=True))
    op.add_column('destinations', sa.Column('formatted_address', sa.String(length=400), nullable=True))

    # ── 2. Drop old attractions table and recreate with full schema ───────────
    # Drop the old table (no data yet, safe to recreate)
    op.drop_index('ix_attractions_id', table_name='attractions')
    op.drop_table('attractions')

    op.create_table(
        'attractions',
        sa.Column('id', sa.Integer(), nullable=False),
        sa.Column('destination_id', sa.Integer(), sa.ForeignKey('destinations.id'), nullable=False),
        sa.Column('google_place_id', sa.String(length=200), nullable=True, unique=True),
        sa.Column('name', sa.String(length=300), nullable=False),
        sa.Column('category', sa.String(length=100), nullable=True),
        sa.Column('description', sa.Text(), nullable=True),
        sa.Column('lat', sa.Float(), nullable=True),
        sa.Column('lng', sa.Float(), nullable=True),
        sa.Column('address', sa.String(length=400), nullable=True),
        sa.Column('rating', sa.Float(), nullable=True),
        sa.Column('user_ratings_total', sa.Integer(), nullable=True),
        sa.Column('avg_visit_minutes', sa.Integer(), nullable=True),
        sa.Column('entry_fee_lkr', sa.Float(), nullable=True),
        sa.Column('photo_url', sa.Text(), nullable=True),
        sa.Column('open_now', sa.Boolean(), nullable=True),
        sa.Column('opening_hours_text', sa.Text(), nullable=True),
        sa.Column('business_status', sa.String(length=50), nullable=True),
        sa.Column('popularity', sa.Float(), nullable=True),
        sa.Column('website', sa.Text(), nullable=True),
        sa.PrimaryKeyConstraint('id'),
    )
    op.create_index('ix_attractions_id', 'attractions', ['id'], unique=False)
    op.create_index('ix_attractions_destination_id', 'attractions', ['destination_id'], unique=False)

    # ── 3. Create the new hotels table ────────────────────────────────────────
    op.create_table(
        'hotels',
        sa.Column('id', sa.Integer(), nullable=False),
        sa.Column('destination_id', sa.Integer(), sa.ForeignKey('destinations.id'), nullable=False),
        sa.Column('google_place_id', sa.String(length=200), nullable=True, unique=True),
        sa.Column('name', sa.String(length=300), nullable=False),
        sa.Column('address', sa.String(length=400), nullable=True),
        sa.Column('rating', sa.Float(), nullable=True),
        sa.Column('user_ratings_total', sa.Integer(), nullable=True),
        sa.Column('price_level', sa.Integer(), nullable=True),
        sa.Column('price_per_night_lkr', sa.Float(), nullable=True),
        sa.Column('photo_url', sa.Text(), nullable=True),
        sa.Column('business_status', sa.String(length=50), nullable=True),
        sa.Column('website', sa.Text(), nullable=True),
        sa.Column('phone', sa.String(length=50), nullable=True),
        sa.Column('lat', sa.Float(), nullable=True),
        sa.Column('lng', sa.Float(), nullable=True),
        sa.PrimaryKeyConstraint('id'),
    )
    op.create_index('ix_hotels_id', 'hotels', ['id'], unique=False)
    op.create_index('ix_hotels_destination_id', 'hotels', ['destination_id'], unique=False)


def downgrade():
    # ── Remove hotels table ───────────────────────────────────────────────────
    op.drop_index('ix_hotels_destination_id', table_name='hotels')
    op.drop_index('ix_hotels_id', table_name='hotels')
    op.drop_table('hotels')

    # ── Restore old slim attractions table ────────────────────────────────────
    op.drop_index('ix_attractions_destination_id', table_name='attractions')
    op.drop_index('ix_attractions_id', table_name='attractions')
    op.drop_table('attractions')

    op.create_table(
        'attractions',
        sa.Column('id', sa.Integer(), nullable=False),
        sa.Column('destination_id', sa.Integer(), sa.ForeignKey('destinations.id'), nullable=False),
        sa.Column('name', sa.String(length=200), nullable=False),
        sa.Column('category', sa.String(length=80), nullable=True),
        sa.Column('lat', sa.Float(), nullable=True),
        sa.Column('lng', sa.Float(), nullable=True),
        sa.Column('avg_visit_minutes', sa.Integer(), nullable=True),
        sa.Column('entry_fee_lkr', sa.Float(), nullable=True),
        sa.Column('rating', sa.Float(), nullable=True),
        sa.Column('popularity', sa.Float(), nullable=True),
        sa.PrimaryKeyConstraint('id'),
    )
    op.create_index('ix_attractions_id', 'attractions', ['id'], unique=False)

    # ── Remove new destination columns ────────────────────────────────────────
    op.drop_column('destinations', 'formatted_address')
    op.drop_column('destinations', 'photo_url')
    op.drop_column('destinations', 'user_ratings_total')
    op.drop_column('destinations', 'rating')
    op.drop_column('destinations', 'description')
    op.drop_column('destinations', 'google_place_id')
