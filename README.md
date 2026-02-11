# TravelLanka - Complete Project README

## 🌴 AI-Powered Sri Lanka Travel Planning Application

Academic project implementing an intelligent travel planning system with FastAPI backend and Flutter frontend.

---

## 📋 Project Overview

**Course:** Individual Project (Academic)  
**Duration:** 10 Weeks (Weeks 1-5 Complete)  
**Stack:** FastAPI + PostgreSQL + Flutter + Firebase Auth + Google Maps API (optional)

### Vision

Create an AI-powered conversation agent that helps users plan personalized Sri Lanka travel itineraries based on natural language preferences, with realistic routing, budget optimization, and geographic clustering.

---

## ✅ Weekly Progress

### Week 1: Backend Foundation ✅
- FastAPI server with 17 endpoints
- SQLAlchemy models (User, Conversation, Message, Itinerary, Destination, TransportRoute)
- PostgreSQL database
- Basic AI components (prompt templates, constraint extractor, conversation manager)
- Sample destination data

### Week 2: Authentication & User Management ✅
- Firebase Authentication integration
- JWT token verification middleware
- Protected routes (`/api/users/me`)
- Auto-user creation on first login
- Development mode support (`dev_user_<uid>`)

### Week 3: Conversation Flow & NLP ✅
- 7-state conversation state machine
- Enhanced constraint extraction (budget, dates, group size, interests, transport, places)
- Context-aware AI responses
- Rule-based itinerary generator (v1)
- Automatic itinerary generation on constraint completion
- Refinement logic

### Week 4: Data Layer & Integration ✅
- Expanded to 55 authentic Sri Lankan destinations
- Programmatically generated 150+ transport routes
- Haversine distance calculation helper
- Region clustering (6 regions: Colombo, South Coast, Hill Country, Cultural Triangle, East Coast, North)
- Optional Google Maps Distance Matrix API integration
- Realistic routing and travel time calculations

### Week 5: Flutter Frontend Foundation ✅
- Complete Flutter app with Material 3 design
- **Destination-based theme system** (8 WCAG-compliant themes)
- Dev Mode authentication (no Firebase required)
- Firebase auth scaffolding
- Chat interface with AI conversation
- Dynamic itinerary display with themed UI
- Itinerary history
- User profile management
- Bottom navigation

---

## 🎨 Key Features

### Backend (Python FastAPI)
- ✅ RESTful API with 17 endpoints
- ✅ AI-powered conversation management
- ✅ Constraint extraction from natural language
- ✅ Rule-based itinerary generation
- ✅ Geographic region clustering
- ✅ Realistic routing with 3-tier system:
  1. Google Maps API (if enabled)
  2. Database transport routes
  3. Haversine fallback calculation
- ✅ Firebase JWT authentication
- ✅ Dev mode for testing

### Frontend (Flutter)
- ✅ **Destination-Based Theming System**
  - 8 themes (beach, hill_country, nature, cultural, wildlife, city, adventure, default)
  - WCAG AA compliant
  - Material 3 compatible
  - Runtime theme switching based on itinerary content
- ✅ Dev Mode authentication (test without Firebase)
- ✅ Real-time chat interface
- ✅ Dynamic itinerary display with expandable day cards
- ✅ Transport, accommodation, and cost breakdowns
- ✅ Itinerary history
- ✅ Profile management
- ✅ State management with Provider

---

## 🚀 Quick Start

### Prerequisites

```bash
# Backend
- Python 3.9+
- PostgreSQL 14+
- pip

# Frontend
- Flutter SDK 3.0+
```

### Backend Setup

```bash
# 1. Clone repository
cd "d:\3rd year\Individual Project\TravelLanka"

# 2. Create virtual environment
python -m venv venv
source venv/bin/activate  # Windows: venv\Scripts\activate

# 3. Install dependencies
pip install -r backend/requirements.txt

# 4. Set up database
createdb travellanka
psql -d travellanka -f backend/schema.sql

# 5. Seed data
psql -d travellanka -f backend/seed/seed_destinations.sql
cd backend/seed
python generate_transport_routes.py  # Auto-inserts into DB

# 6. Configure environment
cp .env.example .env
# Edit .env with your DATABASE_URL

# 7. Run backend
python backend/main.py
# Server starts on http://localhost:8000
```

### Frontend Setup

```bash
# 1. Navigate to frontend
cd frontend

# 2. Install dependencies
flutter pub get

# 3. Run app (web recommended for demo)
flutter run -d chrome

# OR Windows desktop
flutter run -d windows
```

### Test the Full Stack

```bash
# Terminal 1: Backend
python backend/main.py

# Terminal 2: Frontend
cd frontend
flutter run -d chrome

# In app:
1. Login with Dev Mode: UID "test"
2. Chat: "5 days in Sri Lanka, budget 200000 LKR, I like beaches and wildlife"
3. Wait for AI to generate itinerary
4. View itinerary with beach/wildlife theme
```

---

## 📁 Project Structure

```
TravelLanka/
├── backend/
│   ├── main.py                    # FastAPI app
│   ├── models.py                  # SQLAlchemy models
│   ├── database.py                # DB connection
│   ├── auth.py                    # Firebase auth middleware
│   ├── schema.sql                 # Database schema
│   ├── ai/
│   │   ├── prompt_templates.py    # LLM prompts
│   │   ├── constraint_extractor.py # NLP constraint extraction
│   │   ├── conversation_manager.py # State machine
│   │   ├── itinerary_generator.py # Rule-based planning
│   │   └── routing.py             # Distance/time calculations
│   ├── services/
│   │   └── google_maps.py         # Optional Maps API
│   └── seed/
│       ├── seed_destinations.sql  # 55 destinations
│       └── generate_transport_routes.py # 150+ routes
├── frontend/
│   ├── lib/
│   │   ├── main.dart              # App entry point
│   │   ├── config.dart            # Configuration
│   │   ├── theme/
│   │   │   └── destination_theme.dart # 8 themes
│   │   ├── services/
│   │   │   ├── auth_service.dart  # Auth logic
│   │   │   └── api_service.dart   # HTTP client
│   │   └── screens/
│   │       ├── splash_screen.dart
│   │       ├── login_screen.dart  # Dev mode toggle
│   │       ├── signup_screen.dart
│   │       ├── home_screen.dart   # Bottom nav
│   │       ├── chat_screen.dart   # AI conversation
│   │       ├── itinerary_screen.dart # Dynamic themes
│   │       ├── itinerary_history_screen.dart
│   │       └── profile_screen.dart
│   └── pubspec.yaml
├── WEEK_1_DEMO.md                 # Week 1 testing
├── WEEK_2_DEMO.md                 # Week 2 auth testing
├── WEEK_3_DEMO.md                 # Week 3 conversation testing
├── WEEK_4_DEMO.md                 # Week 4 data testing
├── WEEK_5_DEMO.md                 # Week 5 Flutter testing
├── WEEK_5_SUMMARY.md              # Week 5 detailed docs
└── README.md                      # This file
```

---

## 🎨 Destination-Based Theme System

One of the unique features of TravelLanka is its **rule-based theming system** that adapts to itinerary content.

### Why Rule-Based?

**Problem:** Figma-generated themes lack:
- Deterministic behavior
- Accessibility compliance
- Academic justification

**Solution:** Map destination categories to predefined, WCAG-compliant themes

### Theme Mapping

| Category | Theme | Primary Color | When Applied |
|----------|-------|---------------|--------------|
| beach | Ocean Blue | #0077BE | Coastal destinations dominate |
| hill_country | Forest Green | #2E7D32 | Tea country, mountains |
| nature | Earth Green | #388E3C | National parks, wildlife |
| cultural | Heritage Warm | #D84315 | Temples, historical sites |
| wildlife | Safari Brown | #6D4C41 | Safari-focused itineraries |
| city | Urban Neutral | #424242 | Urban-heavy trips |
| adventure | Energy Orange | #E65100 | Adventure activities |
| default | Neutral Blue | #1976D2 | App-wide default |

**All themes are WCAG AA compliant (4.5:1 contrast ratio minimum).**

### How It Works

1. User creates itinerary via chat
2. System counts destinations by category
3. Dominant category determines theme
4. Itinerary screen switches to that theme
5. Day cards get subtle colored borders
6. Chat and other screens remain neutral

**Example:**
```
Itinerary with:
- 3 beach destinations
- 2 cultural sites
- 1 wildlife park

→ Beach category dominates
→ Ocean Blue theme applied (#0077BE)
```

---

## 🔐 Authentication

### Dev Mode (Recommended for Testing)

**What:** Test authentication without Firebase infrastructure

**How:**
1. Login screen → "Developer Mode" toggle ON
2. Enter any UID (e.g., "alice", "bob", "test")
3. Token format: `dev_user_<uid>`
4. Works with backend dev mode

**Backend recognizes:**
```
Authorization: Bearer dev_user_alice
```

### Firebase Mode (Optional)

**Setup:**
1. Create Firebase project
2. Add `google-services.json` (Android) / `GoogleService-Info.plist` (iOS)
3. Set `FIREBASE_CREDENTIALS` in backend `.env`
4. Set `firebaseEnabled = true` in frontend `config.dart`

**For Academic Demo: Use Dev Mode** (no cloud setup required)

---

## 📡 API Endpoints

### Public
- `POST /api/signup` - Create account (placeholder)
- `GET /health` - Health check

### Protected (require auth)
```
User:
  GET  /api/users/me           # Get profile
  PATCH /api/users/me          # Update profile

Conversations:
  POST /api/conversations      # Create conversation
  GET  /api/conversations/me   # List conversations
  POST /api/messages           # Send message
  GET  /api/conversations/:id/messages # Get messages

Itineraries:
  GET  /api/itineraries/me     # List itineraries
  GET  /api/itineraries/:id    # Get specific itinerary

Destinations:
  GET  /api/destinations       # List all destinations
```

---

## 🧪 Testing

### Backend

```bash
# Test health
curl http://localhost:8000/health

# Test auth (dev mode)
curl -H "Authorization: Bearer dev_user_test" \
  http://localhost:8000/api/users/me

# Test conversation
curl -X POST -H "Authorization: Bearer dev_user_test" \
  -H "Content-Type: application/json" \
  -d '{}' \
  http://localhost:8000/api/conversations

# Test message
curl -X POST -H "Authorization: Bearer dev_user_test" \
  -H "Content-Type: application/json" \
  -d '{"conversation_id": 1, "content": "I want to visit Sri Lanka for 5 days"}' \
  http://localhost:8000/api/messages
```

### Frontend

See `WEEK_5_DEMO.md` for comprehensive testing checklist.

**Quick Test:**
1. Launch app with dev mode
2. Login as "test"
3. Chat: "7 days, 300000 LKR, beaches and wildlife"
4. Verify itinerary generated
5. Check theme changed to beach/wildlife colors
6. Test navigation between tabs

---

## 🌍 Data

### Destinations (55)
- Colombo Region: 8 destinations
- South Coast: 12 destinations
- Hill Country: 10 destinations
- Cultural Triangle: 12 destinations
- East Coast: 7 destinations
- Northern Region: 6 destinations

**Categories:** beach, hill_country, nature, cultural, wildlife, city, adventure, historical

### Transport Routes (150+)
- Bus routes
- Train routes
- Private car routes
- Tuk-tuk routes

**Generated programmatically** using haversine distance calculations and regional connections.

---

## 🛠️ Tech Stack

### Backend
- **Framework:** FastAPI 0.104.1
- **Database:** PostgreSQL 14+ with SQLAlchemy 2.0.23
- **Authentication:** Firebase Admin SDK 6.2.0
- **AI:** Custom LLM prompt templates (OpenAI-compatible)
- **APIs:** Google Maps Distance Matrix (optional)

### Frontend
- **Framework:** Flutter 3.0+
- **State Management:** Provider 6.1.1
- **HTTP:** http 1.1.2
- **Storage:** shared_preferences 2.2.2
- **Auth:** firebase_auth 4.16.0
- **Design:** Material 3

---

## 📊 Current Statistics

- **Backend Endpoints:** 17
- **Database Tables:** 6 (users, conversations, messages, itineraries, destinations, transport_routes)
- **Destinations:** 55
- **Transport Routes:** 150+
- **Frontend Screens:** 8
- **Themes:** 8 (destination-based)
- **Lines of Code (Backend):** ~3,500
- **Lines of Code (Frontend):** ~2,800

---

## 🎓 Academic Notes

### Design Decisions

**1. Rule-Based Itinerary Generation:**
- Easy to explain and justify
- Predictable and deterministic
- Can be enhanced with ML later

**2. Dev Mode Authentication:**
- No cloud credentials in source control
- Easy for academic examiners to test
- Works on localhost

**3. Region Clustering:**
- Reflects real Sri Lankan geography
- Prevents unrealistic travel sequences (e.g., Colombo → Trincomalee → Galle in one day)

**4. Destination-Based Theming:**
- Clear mapping rules (not arbitrary)
- WCAG accessibility compliance
- Academic-justifiable design choices

**5. Provider for State Management:**
- Official Flutter recommendation
- Simple to explain
- Lower learning curve than Bloc/Riverpod

### Future Enhancements (Week 6+)

- [ ] Real-time itinerary refinement in chat
- [ ] Map view with Google Maps Flutter
- [ ] Offline mode (Hive/sqflite)
- [ ] Push notifications
- [ ] Image galleries for destinations
- [ ] Weather API integration
- [ ] Currency converter
- [ ] Unit/widget tests

---

## 🐛 Troubleshooting

**Backend won't start:**
- Check PostgreSQL is running
- Verify DATABASE_URL in `.env`
- Check port 8000 is free

**Frontend connection error:**
- Verify backend is running on http://localhost:8000
- Update `lib/config.dart` if backend URL changed
- Check CORS settings in backend

**Firebase errors:**
- Use Dev Mode for testing (no Firebase required)
- Check Firebase config files if using Firebase mode

**Theme not changing:**
- Themes only apply to Itinerary screens
- Chat/Profile remain neutral
-Requires at least one itinerary with categorized destinations

---

## 📄 Documentation

- `WEEK_1_DEMO.md` - Backend foundation testing
- `WEEK_2_DEMO.md` - Authentication testing
- `WEEK_3_DEMO.md` - Conversation flow testing
- `WEEK_4_DEMO.md` - Data layer testing
- `WEEK_5_DEMO.md` - Flutter frontend testing
- `WEEK_5_SUMMARY.md` - Detailed Week 5 implementation
- `frontend/README.md` - Flutter-specific docs

---

## 🎉 Status

**Weeks 1-5: COMPLETE ✅**

All core functionality implemented and tested.
Backend and frontend integrate seamlessly.
Dev Mode enables immediate testing without cloud setup.
Destination-based theming provides unique academic contribution.

**Ready for Week 6 development.**

---

## 👤 Author

Academic Individual Project  
2026

---

**Week 5 COMPLETE and READY FOR Week 6** ✅
