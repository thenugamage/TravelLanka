# Week 5 Setup & Demo Checklist

## Project: TravelLanka - Flutter Frontend Foundation

### ✅ Prerequisites

- [ ] Flutter SDK installed (`flutter --version`)
- [ ] Backend running on http://localhost:8000
- [ ] PostgreSQL database seeded with Week 4 data

---

## 📁 Project Structure

```
frontend/
├── lib/
│   ├── main.dart                          # App entry point
│   ├── config.dart                        # App configuration
│   ├── theme/
│   │   └── destination_theme.dart         # Destination-based themes
│   ├── services/
│   │   ├── auth_service.dart              # Auth (Firebase + Dev mode)
│   │   └── api_service.dart               # Backend API client
│   └── screens/
│       ├── splash_screen.dart             # Splash & auth gate
│       ├── login_screen.dart              # Login (Dev mode toggle)
│       ├── signup_screen.dart             # Signup (Firebase)
│       ├── home_screen.dart               # Bottom nav container
│       ├── chat_screen.dart               # AI conversation
│       ├── itinerary_screen.dart          # Latest itinerary display
│       ├── itinerary_history_screen.dart  # Past itineraries
│       └── profile_screen.dart            # User profile
└── pubspec.yaml                           # Dependencies
```

---

## 🚀 Setup Commands

### Windows PowerShell / Git Bash

```bash
# Navigate to frontend folder
cd "d:\3rd year\Individual Project\TravelLanka\frontend"

# Check Flutter installation
flutter doctor

# Get dependencies
flutter pub get

# Run the app (web)
flutter run -d chrome

# OR run on Windows desktop
flutter run -d windows

# OR run on connected Android device
flutter run
```

---

## 🎨 Destination Theme System

### Category → Theme Mapping

| Category | Theme Name | Primary Color | Use Case |
|----------|------------|---------------|----------|
| beach | Ocean Blue | #0077BE | Coastal destinations |
| hill_country | Forest Green | #2E7D32 | Tea country, mountains |
| nature | Earth Green | #388E3C | Nat parks, wilderness |
| cultural | Heritage Warm | #D84315 | Temples, historical sites |
| wildlife | Safari Brown | #6D4C41 | Safari, national parks |
| city | Urban Neutral | #424242 | Colombo, urban areas |
| adventure | Energy Orange | #E65100 | Activities, adventure |
| default | Neutral Blue | #1976D2 | App-wide default |

### Theme Features:
- **WCAG AA compliant** contrast ratios
- **Material 3 compatible**
- **Deterministic** - same category = same theme
- **Runtime switching** - itinerary screens adapt to dominant category

---

## 🧪 Testing Checklist

### 1. Dev Mode Authentication
```
1. Open app → Login screen
2. Ensure "Developer Mode" toggle is ON (amber background)
3. Enter any UID (e.g., "alice", "bob", "test")
4. Click "Login"
✓ Should navigate to Home screen
✓ Token stored as: dev_user_<uid>
```

### 2. Profile Screen
```
1. Bottom nav → tap "Profile"
2. Verify user email displays (or "User")
3. Tap "Edit" icon (top-right)
4. Modify fields: Country, Budget, Travel Style, Transport Preference
5. Tap "Save Changes"
✓ Should show "Profile updated successfully" snackbar
✓ Verify changes persist after refresh
```

### 3. Chat Screen
```
1. Bottom nav → tap "Chat"
2. Verify welcome message appears
3. Send message: "I want to visit Sri Lanka for 5 days with a budget of 200000 LKR"
4. Wait for AI response
✓ Should see loading indicator
✓ Should receive context-aware response
✓ Message bubbles aligned (user right, AI left)

5. Continue conversation:
   - "I like beaches and wildlife"
   - "I prefer private transport"
✓ AI should acknowledge previous inputs
✓ Eventually generates itinerary and shows snackbar
```

### 4. Itinerary Screen (Theme Testing)
```
1. After itinerary generated, bottom nav → tap "Itinerary"
2. Verify theme changes based on itinerary category:
   - Beach-heavy itinerary → Ocean Blue theme
   - Cultural sites → Heritage Warm theme
   - Mixed → Dominant category theme
   
✓ Verify day cards have colored borders
✓ Tap day card to expand
✓ Verify transport details, destinations, accommodation shown
✓ Verify total cost breakdown
```

### 5. Itinerary History
```
1. Bottom nav → tap "History"
2. Verify list of past itineraries
3. Tap "..." menu → "View"
✓ Should open detail screen with correct theme
4. Tap "..." menu → "Duplicate"
✓ Should show placeholder alert (not implemented backend-side)
```

### 6. Logout
```
1. Bottom nav → Profile
2. Scroll down → tap "Logout"
✓ Should return to Login screen
✓ Verify dev UID cleared
✓ Re-login works
```

---

## 🔧 Configuration

### Backend URL
Edit `lib/config.dart`:
```dart
static const String baseUrl = 'http://localhost:8000'; // Change to your backend
```

### Firebase Setup (Optional)
If enabling Firebase:
1. Add `google-services.json` (Android) / `GoogleService-Info.plist` (iOS)
2. Set `firebaseEnabled = true` in `config.dart`
3. Uncomment Firebase code in `auth_service.dart`

**For Week 5 Demo: Use Dev Mode (no Firebase required)**

---

## 📊 API Endpoints Used

```
POST /api/conversations          # Create conversation
POST /api/messages               # Send message
GET  /api/conversations/me       # List conversations
GET  /api/itineraries/me         # List itineraries
GET  /api/itineraries/:id        # Get itinerary
GET  /api/users/me               # Get profile
PATCH /api/users/me              # Update profile
```

All requests include:
```
Authorization: Bearer dev_user_<uid>
```

---

## ✨ Key Features Delivered

### Authentication
- ✅ Dev Mode toggle for testing without Firebase
- ✅ Dev token format: `dev_user_<uid>`
- ✅ Firebase placeholder (easily enabled later)
- ✅ Persistent login state (SharedPreferences)

### Theme System
- ✅ 8 destination-based themes
- ✅ WCAG AA contrast compliance
- ✅ Material 3 compatibility
- ✅ Runtime theme switching for itinerary screens
- ✅ Subtle color accents on day cards

### Chat Interface
- ✅ Real-time conversation with AI
- ✅ Message bubbles (user/assistant)
- ✅ Loading indicators
- ✅ Context-aware responses
- ✅ Itinerary generation notification

### Itinerary Display
- ✅ Dynamic theming based on destination category
- ✅ Expandable day cards
- ✅ Transport details (mode, duration, cost)
- ✅ Destination info with descriptions
- ✅ Accommodation details
- ✅ Cost breakdown

### State Management
- ✅ Provider for auth service
- ✅ API service depends on auth
- ✅ Shared state across screens

---

## 🎯 Demo Flow

### End-to-End Demo Script

```
1. START
   - flutter run -d chrome
   - App opens → Splash screen → Login screen (dev mode ON)

2. LOGIN
   - Enter UID: "demo_user"
   - Click Login
   - Home screen loads → Chat tab active

3. CHAT
   - Send: "I want to explore Sri Lanka for 7 days, budget 300000 LKR, interested in beaches and wildlife"
   - AI responds with questions
   - Continue: "I prefer private transport"
   - AI generates itinerary → snackbar appears

4. ITINERARY
   - Tap "Itinerary" tab
   - Note: Theme changed to beach/wildlife colors
   - Tap Day 1 card → expands
   - View transport, destinations, accommodation

5. HISTORY
   - Tap "History" tab
   - View list of past itineraries
   - Tap "..." → "View" → opens detail screen

6. PROFILE
   - Tap "Profile" tab
   - Tap "Edit" → modify fields
   - Save → verify snackbar

7. LOGOUT
   - Tap "Logout"
   - Return to Login screen
```

---

## 📝 Academic Notes

### Why Dev Mode?
- **Testing without infrastructure**: No Firebase setup required for academic demos
- **Deterministic**: Same UID = same user (easy to reproduce test cases)
- **Transparent**: Token format is visible and understandable

### Why Rule-Based Theming?
- **Consistency**: Same category always gets same visual treatment
- **Accessibility**: All themes meet WCAG AA standards
- **Maintainability**: Easy to explain and modify
- **Academic justification**: Clear mapping rules vs. arbitrary design choices

### Why Provider?
- **Simplicity**: Lightweight state management for academic project
- **Official**: Recommended by Flutter team
- **Testable**: Easy to unit test services

---

## ✅ Week 5 Completion Criteria

- [x] Flutter project created in `/frontend`
- [x] Dependencies installed (Firebase, HTTP, Provider)
- [x] Dev Mode authentication functional
- [x] All 8 screens implemented
- [x] Bottom navigation working
- [x] Destination-based theming system
- [x] API integration complete
- [x] Chat → Itinerary flow working
- [x] Profile CRUD operations
- [x] No backend refactoring required
- [x] Copy-paste ready code
- [x] Documentation complete

---

**Week 5 COMPLETE and READY FOR Week 6** ✅
