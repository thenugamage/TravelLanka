-- Week 3: Add conversation state field
-- Add state tracking to conversations table

ALTER TABLE conversations ADD COLUMN IF NOT EXISTS state VARCHAR(50) DEFAULT 'greeting';
