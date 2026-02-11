-- Week 2: User Profile Fields Migration
-- Add new profile fields to users table

ALTER TABLE users ADD COLUMN IF NOT EXISTS country VARCHAR(100);
ALTER TABLE users ADD COLUMN IF NOT EXISTS default_budget INTEGER;
ALTER TABLE users ADD COLUMN IF NOT EXISTS travel_style VARCHAR(50);
ALTER TABLE users ADD COLUMN IF NOT EXISTS transport_preference VARCHAR(50);
