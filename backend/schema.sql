-- TravelLanka Database Schema
-- PostgreSQL Database Initialization Script

-- Drop existing tables if they exist (for development)
DROP TABLE IF EXISTS itineraries CASCADE;
DROP TABLE IF EXISTS transport_routes CASCADE;
DROP TABLE IF EXISTS destinations CASCADE;
DROP TABLE IF EXISTS messages CASCADE;
DROP TABLE IF EXISTS conversations CASCADE;
DROP TABLE IF EXISTS users CASCADE;

-- Drop custom types if they exist
DROP TYPE IF EXISTS user_role CASCADE;
DROP TYPE IF EXISTS conversation_status CASCADE;
DROP TYPE IF EXISTS itinerary_status CASCADE;
DROP TYPE IF EXISTS transport_mode CASCADE;

-- Create custom enum types
CREATE TYPE user_role AS ENUM ('user', 'admin');
CREATE TYPE conversation_status AS ENUM ('active', 'completed', 'abandoned');
CREATE TYPE itinerary_status AS ENUM ('draft', 'generated', 'refined', 'finalized');
CREATE TYPE transport_mode AS ENUM ('bus', 'train', 'car', 'taxi', 'tuktuk', 'flight');

-- Users table
CREATE TABLE users (
    id SERIAL PRIMARY KEY,
    firebase_uid VARCHAR(128) NOT NULL UNIQUE,
    email VARCHAR(255) NOT NULL UNIQUE,
    display_name VARCHAR(255),
    role user_role NOT NULL DEFAULT 'user',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_users_firebase_uid ON users(firebase_uid);
CREATE INDEX idx_users_email ON users(email);

-- Conversations table
CREATE TABLE conversations (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    status conversation_status NOT NULL DEFAULT 'active',
    constraints JSONB DEFAULT '{}',
    started_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    completed_at TIMESTAMP
);

CREATE INDEX idx_conversations_user_id ON conversations(user_id);
CREATE INDEX idx_conversations_status ON conversations(status);

-- Messages table
CREATE TABLE messages (
    id SERIAL PRIMARY KEY,
    conversation_id INTEGER NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
    role VARCHAR(20) NOT NULL,
    content TEXT NOT NULL,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_messages_conversation_id ON messages(conversation_id);

-- Destinations table
CREATE TABLE destinations (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    category VARCHAR(100),
    district VARCHAR(100),
    province VARCHAR(100),
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    estimated_duration_hours DOUBLE PRECISION,
    best_season VARCHAR(100),
    entrance_fee_local INTEGER DEFAULT 0,
    entrance_fee_foreign INTEGER DEFAULT 0,
    average_activity_cost INTEGER DEFAULT 0,
    tags JSONB DEFAULT '[]',
    image_urls JSONB DEFAULT '[]',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_destinations_name ON destinations(name);
CREATE INDEX idx_destinations_district ON destinations(district);
CREATE INDEX idx_destinations_category ON destinations(category);

-- Transport routes table
CREATE TABLE transport_routes (
    id SERIAL PRIMARY KEY,
    from_destination_id INTEGER NOT NULL REFERENCES destinations(id) ON DELETE CASCADE,
    to_destination_id INTEGER NOT NULL REFERENCES destinations(id) ON DELETE CASCADE,
    mode transport_mode NOT NULL,
    duration_minutes INTEGER NOT NULL,
    distance_km DOUBLE PRECISION,
    cost_min INTEGER,
    cost_max INTEGER,
    notes TEXT,
    frequency VARCHAR(100)
);

CREATE INDEX idx_transport_from_dest ON transport_routes(from_destination_id);
CREATE INDEX idx_transport_to_dest ON transport_routes(to_destination_id);
CREATE INDEX idx_transport_mode ON transport_routes(mode);

-- Itineraries table
CREATE TABLE itineraries (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    conversation_id INTEGER NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
    status itinerary_status NOT NULL DEFAULT 'draft',
    title VARCHAR(255),
    duration_days INTEGER NOT NULL,
    total_budget_lkr INTEGER NOT NULL,
    itinerary_data JSONB NOT NULL,
    generation_metadata JSONB DEFAULT '{}',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_itineraries_user_id ON itineraries(user_id);
CREATE INDEX idx_itineraries_conversation_id ON itineraries(conversation_id);
CREATE INDEX idx_itineraries_status ON itineraries(status);

-- Function to update updated_at timestamp
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Triggers for updated_at
CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_destinations_updated_at BEFORE UPDATE ON destinations
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_itineraries_updated_at BEFORE UPDATE ON itineraries
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- Insert sample destinations (Sri Lanka)
INSERT INTO destinations (name, description, category, district, province, latitude, longitude, estimated_duration_hours, best_season, entrance_fee_foreign, average_activity_cost, tags) VALUES
('Sigiriya Rock Fortress', 'Ancient rock fortress and palace ruins, UNESCO World Heritage Site', 'historical', 'Matale', 'Central', 7.9570, 80.7603, 3.0, 'January-April', 5400, 2000, '["historical", "unesco", "landmark"]'),
('Temple of the Tooth', 'Sacred Buddhist temple in Kandy containing a relic of Buddha', 'cultural', 'Kandy', 'Central', 7.2940, 80.6410, 2.0, 'Year-round', 2000, 1000, '["cultural", "religious", "unesco"]'),
('Yala National Park', 'Premier wildlife sanctuary with leopards and elephants', 'wildlife', 'Hambantota', 'Southern', 6.3720, 81.5198, 4.0, 'February-July', 4000, 8000, '["wildlife", "safari", "nature"]'),
('Galle Fort', 'Historic fortified city, UNESCO World Heritage Site', 'historical', 'Galle', 'Southern', 6.0328, 80.2170, 3.0, 'Year-round', 0, 1500, '["historical", "unesco", "coastal"]'),
('Ella', 'Scenic hill country town with hiking trails and tea plantations', 'nature', 'Badulla', 'Uva', 6.8667, 81.0467, 6.0, 'December-March', 0, 2500, '["nature", "hiking", "scenic"]'),
('Nuwara Eliya', 'Hill station known as Little England with tea estates', 'nature', 'Nuwara Eliya', 'Central', 6.9497, 80.7891, 5.0, 'January-April', 0, 3000, '["nature", "tea", "scenic"]'),
('Mirissa Beach', 'Beautiful beach town, popular for whale watching', 'beach', 'Matara', 'Southern', 5.9467, 80.4683, 4.0, 'November-April', 0, 3500, '["beach", "whale-watching", "coastal"]'),
('Unawatuna Beach', 'Picturesque crescent beach with coral reefs', 'beach', 'Galle', 'Southern', 6.0103, 80.2506, 3.0, 'November-April', 0, 2000, '["beach", "snorkeling", "coastal"]'),
('Polonnaruwa', 'Medieval capital with ancient ruins, UNESCO World Heritage Site', 'historical', 'Polonnaruwa', 'North Central', 7.9403, 81.0188, 4.0, 'February-September', 3900, 2000, '["historical", "unesco", "ruins"]'),
('Anuradhapura', 'Ancient city with sacred Buddhist sites, UNESCO World Heritage Site', 'cultural', 'Anuradhapura', 'North Central', 8.3114, 80.4037, 5.0, 'February-September', 3900, 1500, '["cultural", "historical", "unesco"]');

-- Insert sample transport routes
INSERT INTO transport_routes (from_destination_id, to_destination_id, mode, duration_minutes, distance_km, cost_min, cost_max, notes) VALUES
-- Colombo to major destinations
(1, 2, 'bus', 240, 148, 300, 500, 'Regular bus service'),
(1, 2, 'car', 180, 148, 8000, 12000, 'Private hire'),
(2, 5, 'train', 420, 280, 400, 1500, 'Scenic train journey'),
(4, 7, 'bus', 90, 44, 150, 300, 'Coastal road'),
(5, 6, 'bus', 150, 70, 250, 400, 'Hill country route');
