# TravelLanka Backend

FastAPI backend for TravelLanka AI-powered travel itinerary planner.

## Setup Instructions

### Prerequisites
- Python 3.10 or higher
- PostgreSQL 14 or higher
- OpenAI API key OR Google Gemini API key

### Installation

1. **Clone the repository** (if not already done)

2. **Navigate to backend directory**
```bash
cd backend
```

3. **Create virtual environment**
```bash
python -m venv venv
```

4. **Activate virtual environment**

Windows:
```bash
venv\Scripts\activate
```

Linux/Mac:
```bash
source venv/bin/activate
```

5. **Install dependencies**
```bash
pip install -r requirements.txt
```

6. **Set up environment variables**

Copy `.env.example` to `.env`:
```bash
copy .env.example .env  # Windows
cp .env.example .env    # Linux/Mac
```

Edit `.env` and add your configuration:
- Database credentials
- OpenAI or Gemini API key
- Firebase credentials path

### Database Setup

1. **Create PostgreSQL database**
```bash
createdb travellanka_db
```

Or using psql:
```sql
CREATE DATABASE travellanka_db;
CREATE USER travellanka_user WITH PASSWORD 'your_password';
GRANT ALL PRIVILEGES ON DATABASE travellanka_db TO travellanka_user;
```

2. **Run the schema**
```bash
psql -U travellanka_user -d travellanka_db -f schema.sql
```

Or from Python:
```bash
python -c "from database import engine, Base; from models import *; Base.metadata.create_all(engine)"
```

### Running the Application

**Development mode:**
```bash
python main.py
```

Or using uvicorn directly:
```bash
uvicorn main:app --reload --host 0.0.0.0 --port 8000
```

The API will be available at: `http://localhost:8000`

API documentation (Swagger UI): `http://localhost:8000/docs`

Alternative API documentation (ReDoc): `http://localhost:8000/redoc`

## Project Structure

```
backend/
├── main.py                  # FastAPI application entry point
├── config.py                # Configuration management
├── database.py              # Database connection and session
├── models.py                # SQLAlchemy models
├── schema.sql               # PostgreSQL database schema
├── requirements.txt         # Python dependencies
├── .env.example             # Environment variables template
└── ai/                      # AI components
    ├── __init__.py
    ├── prompt_templates.py  # LLM prompts
    ├── constraint_extractor.py  # Constraint extraction logic
    └── conversation_manager.py  # Conversation state management
```

## API Endpoints

### Health Check
- `GET /` - Root endpoint
- `GET /health` - Health check

### Users
- `POST /api/users` - Create user
- `GET /api/users/{user_id}` - Get user by ID
- `GET /api/users/firebase/{firebase_uid}` - Get user by Firebase UID

### Conversations
- `POST /api/conversations` - Start new conversation
- `GET /api/conversations/{conversation_id}` - Get conversation
- `GET /api/conversations/{conversation_id}/messages` - Get conversation messages

### Messages
- `POST /api/messages` - Send message and get AI response

### Destinations
- `GET /api/destinations` - List destinations (with optional filters)
- `GET /api/destinations/{destination_id}` - Get destination details

### Itineraries
- `GET /api/itineraries/user/{user_id}` - Get user's itineraries

## Features

### Week 1 Implementation
✅ FastAPI application structure  
✅ PostgreSQL database models  
✅ User management  
✅ Conversation tracking  
✅ Message storage  
✅ Destination database  
✅ Transport routes  
✅ AI conversation manager  
✅ Constraint extraction  
✅ Multi-provider AI support (OpenAI/Gemini)  

## Database Schema

- **users** - User accounts
- **conversations** - Conversation sessions
- **messages** - Chat messages
- **destinations** - Sri Lankan tourist destinations
- **transport_routes** - Transport options between destinations
- **itineraries** - Generated travel itineraries

## Configuration

Key environment variables:
- `DATABASE_URL` - PostgreSQL connection string
- `AI_PROVIDER` - "openai" or "gemini"
- `OPENAI_API_KEY` - OpenAI API key
- `GEMINI_API_KEY` - Google Gemini API key
- `FIREBASE_CREDENTIALS_PATH` - Path to Firebase credentials

## Testing

Run basic API test:
```bash
curl http://localhost:8000/health
```

Expected response:
```json
{
  "status": "healthy",
  "timestamp": "2026-02-06T...",
  "database": "connected"
}
```

## Next Steps

Week 2 will implement:
- Firebase Authentication integration
- User profile management
- Session handling
- Protected routes

## Academic Notes

This is an academic prototype for BSc (Hons) Software Engineering Final Year Project.
Focus is on demonstrating AI/NLP capabilities for travel planning.
