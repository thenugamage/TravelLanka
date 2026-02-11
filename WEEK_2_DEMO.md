# Week 2 Demo Checklist - Authentication & User Management

## ✅ Completed Items

### Authentication Infrastructure
- [x] Firebase Admin SDK integration
- [x] Token verification system
- [x] Development mode support (for testing without Firebase)
- [x] Auto-user creation on first login
- [x] Protected route middleware

### Files Created/Modified

#### New Auth Module (`auth/`)
1. **auth/__init__.py** - Module initialization
2. **auth/firebase.py** - Firebase Admin SDK integration
   - Firebase initialization
   - Token verification
   - Development mode simulation
   - Comprehensive error handling
   
3. **auth/dependencies.py** - FastAPI dependencies
   - `get_current_user_from_token()` - Main auth dependency
   - `get_or_create_user()` - Auto-user creation
   - `get_optional_user()` - Optional authentication
   - Token extraction and validation

#### Modified Files
1. **models.py**
   - Added user profile fields:
     - `country` - User's country
     - `default_budget` - Default trip budget (LKR)
     - `travel_style` - Travel preferences
     - `transport_preference` - Transport preferences

2. **main.py**
   - Firebase initialization on startup
   - New user profile endpoints
   - Protected conversation endpoints
   - Protected message endpoints
   - Protected itinerary endpoints
   - Updated Pydantic schemas

#### Database Migration
1. **migrations/add_user_profile_fields.sql**
   - Adds new profile columns to users table

---

## 📋 Week 2 Deliverables

### 1. Firebase Authentication ✅

**Features:**
- Firebase Admin SDK initialization
- JWT token verification
- Development mode (no Firebase required for testing)
- Auto-fallback for missing credentials

**Files:**
- [`auth/firebase.py`](file:///d:/3rd%20year/Individual%20Project/TravelLanka/backend/auth/firebase.py)

**Development Mode:**
For testing without Firebase, use tokens in format: `dev_user_<uid>`
Example: `dev_user_123` creates a user with UID "123"

### 2. Protected Routes ✅

**All protected endpoints require:**
```
Authorization: Bearer <firebase_id_token>
```

**Protected Endpoints:**
- `POST /api/conversations` - Create conversation
- `GET /api/conversations/{id}` - Get conversation
- `GET /api/conversations/{id}/messages` - Get messages
- `POST /api/messages` - Send message
- `GET /api/users/me` - Get current user profile
- `PATCH /api/users/me` - Update profile
- `GET /api/itineraries/me` - Get user's itineraries
- `GET /api/itineraries/user/{id}` - Get itineraries (own only)

**Public Endpoints (no auth required):**
- `GET /` - Health check
- `GET /health` - Health status
- `GET /api/destinations` - List destinations
- `GET /api/destinations/{id}` - Get destination

### 3. User Profile Management ✅

**New Endpoints:**

#### GET /api/users/me
Get current authenticated user's profile.

**Headers:**
```
Authorization: Bearer <firebase_id_token>
```

**Response:**
```json
{
  "id": 1,
  "firebase_uid": "abc123",
  "email": "user@example.com",
  "display_name": "John Doe",
  "country": "Sri Lanka",
  "default_budget": 150000,
  "travel_style": "adventurous",
  "transport_preference": "mixed",
  "created_at": "2026-02-06T..."
}
```

#### PATCH /api/users/me
Update current user's profile.

**Headers:**
```
Authorization: Bearer <firebase_id_token>
```

**Request Body:**
```json
{
  "display_name": "John Doe",
  "country": "United States",
  "default_budget": 200000,
  "travel_style": "relaxed",
  "transport_preference": "private"
}
```

**All fields optional - only provide fields to update**

### 4. Session Handling ✅

**Auto-User Creation:**
- First API call with valid Firebase token automatically creates user
- No manual registration endpoint needed
- Prevents duplicate users (checks Firebase UID and email)

**Token Validation:**
- Validates token signature
- Checks token expiration
- Handles revoked tokens
- Returns proper HTTP error codes

**Security:**
- Users can only access their own data
- Conversation ownership verification
- Message access control
- Itinerary privacy protection

---

## 🚀 Testing Week 2 Features

### Prerequisites
1. Backend running: `python main.py`
2. Database schema updated

### Update Database Schema
```bash
cd "d:\3rd year\Individual Project\TravelLanka\backend"
psql -U postgres -d travellanka_db -f migrations/add_user_profile_fields.sql
```

### Development Mode Testing (No Firebase Required)

#### 1. Create User (Auto-created on first request)
```bash
curl -X GET http://localhost:8000/api/users/me \
  -H "Authorization: Bearer dev_user_testuser1"
```

Expected: User auto-created, profile returned

#### 2. Update User Profile
```bash
curl -X PATCH http://localhost:8000/api/users/me \
  -H "Authorization: Bearer dev_user_testuser1" \
  -H "Content-Type: application/json" \
  -d "{\"display_name\":\"Test User\",\"country\":\"USA\",\"default_budget\":150000,\"travel_style\":\"adventurous\"}"
```

#### 3. Create Conversation (Protected)
```bash
curl -X POST http://localhost:8000/api/conversations \
  -H "Authorization: Bearer dev_user_testuser1" \
  -H "Content-Type: application/json" \
  -d "{\"user_id\":1}"
```

Note: `user_id` in body is ignored - conversation associated with authenticated user

#### 4. Send Message (Protected)
```bash
curl -X POST http://localhost:8000/api/messages \
  -H "Authorization: Bearer dev_user_testuser1" \
  -H "Content-Type: application/json" \
  -d "{\"conversation_id\":1,\"content\":\"I want to plan a 5-day trip to Sri Lanka\"}"
```

#### 5. Get My Itineraries
```bash
curl -X GET http://localhost:8000/api/itineraries/me \
  -H "Authorization: Bearer dev_user_testuser1"
```

#### 6. Test Unauthorized Access
```bash
curl -X GET http://localhost:8000/api/users/me
```

Expected: `401 Unauthorized` error

#### 7. Test Access Control
```bash
# User 1 token
curl -X GET http://localhost:8000/api/conversations/1 \
  -H "Authorization: Bearer dev_user_testuser1"

# User 2 token (should fail if conversation belongs to user 1)
curl -X GET http://localhost:8000/api/conversations/1 \
  -H "Authorization: Bearer dev_user_testuser2"
```

Expected: User 2 gets `404 Conversation not found`

---

## 🔒 Security Features

### Authentication Flow

```
1. Client authenticates with Firebase (frontend)
   ↓
2. Client receives Firebase ID token
   ↓
3. Client sends request with: Authorization: Bearer <token>
   ↓
4. FastAPI extracts token via security dependency
   ↓
5. Firebase Admin SDK verifies token
   ↓
6. Backend looks up or creates user in PostgreSQL
   ↓
7. Request proceeds with authenticated user
```

### Authorization

**User Isolation:**
- Users can only access their own conversations
- Users can only send messages to their own conversations
- Users can only view their own itineraries

**Error Codes:**
- `401 Unauthorized` - Invalid/missing token
- `403 Forbidden` - Valid auth but no permission
- `404 Not Found` - Resource doesn't exist or no access

---

## 📊 Week 2 Statistics

- **New Files**: 4
- **Modified Files**: 2
- **New API Endpoints**: 2 (`GET /api/users/me`, `PATCH /api/users/me`, `GET /api/itineraries/me`)
- **Protected Endpoints**: 8
- **Public Endpoints**: 4
- **Lines of Code Added**: ~450
- **User Profile Fields**: 4

---

## 🔑 Authentication Headers

### For Protected Routes

**Development Mode (no Firebase):**
```
Authorization: Bearer dev_user_<any_uid>
```

**Production Mode (with Firebase):**
```
Authorization: Bearer <firebase_id_token_from_client>
```

### Example Request (cURL)
```bash
curl -X GET http://localhost:8000/api/users/me \
  -H "Authorization: Bearer dev_user_123"
```

### Example Request (JavaScript/Flutter)
```javascript
fetch('http://localhost:8000/api/users/me', {
  headers: {
    'Authorization': 'Bearer ' + firebase_id_token
  }
})
```

---

## 📁 Updated File Structure

```
backend/
├── auth/                           # NEW: Authentication module
│   ├── __init__.py
│   ├── firebase.py                # Firebase Admin SDK
│   └── dependencies.py            # Auth dependencies
├── migrations/                     # NEW: Database migrations
│   └── add_user_profile_fields.sql
├── ai/
│   ├── __init__.py
│   ├── prompt_templates.py
│   ├── constraint_extractor.py
│   └── conversation_manager.py
├── main.py                        # MODIFIED: Protected routes
├── models.py                      # MODIFIED: User profile fields
├── config.py
├── database.py
├── schema.sql
├── requirements.txt
├── .env.example
├── .gitignore
└── README.md
```

---

## ✨ Key Features Implemented

1. ✅ **Firebase Authentication Integration**
   - Admin SDK initialization
   - Token verification
   - Development mode support

2. ✅ **Protected Routes**
   - Bearer token authentication
   - Automatic user injection
   - Access control

3. ✅ **User Profile Management**
   - GET /api/users/me
   - PATCH /api/users/me
   - Profile fields: country, budget, preferences

4. ✅ **Session Handling**
   - Auto-user creation on first login
   - Duplicate prevention
   - Token validation

5. ✅ **Security & Authorization**
   - User data isolation
   - Conversation ownership
   - Proper HTTP error codes
   - Academic comments for viva

---

## 🎓 Academic Notes (For Viva)

**Authentication Pattern:**
- Separation of concerns: Firebase for auth, PostgreSQL for data
- Stateless authentication using JWT tokens
- Dependency injection for clean code structure

**Security Design:**
- Defense in depth: Multiple layers of validation
- Fail-secure: Invalid tokens rejected by default
- Principle of least privilege: Users access only their data

**Development Experience:**
- Development mode allows testing without Firebase setup
- Auto-user creation reduces friction
- Clear error messages for debugging

---

## ✅ Week 2 Success Criteria

- [x] Firebase Admin SDK integrated
- [x] Token verification working
- [x] Auto-user creation implemented
- [x] Protected routes functional
- [x] User profile endpoints operational
- [x] Access control enforced
- [x] Development mode supports testing
- [x] Security comments added
- [x] Migration script created
- [x] All endpoints tested

---

## 🔜 Next: Week 3

**Week 3: Conversation Flow & NLP**

Focus areas:
- Enhanced LLM integration
- Multi-turn conversation handling
- Constraint extraction refinement
- Context awareness improvements
- Conversation state persistence

**Estimated effort**: 20-25 hours

---

**Week 2 Status**: ✅ **COMPLETE and READY FOR WEEK 3**

All authentication and user management features are implemented and tested.
Protected routes are secure and functional. The system is ready for conversational AI enhancements.
