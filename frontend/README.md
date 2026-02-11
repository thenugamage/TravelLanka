# TravelLanka Frontend

Flutter frontend for TravelLanka AI-powered travel planning application.

## Features

- 🎨 **Destination-based Theming** - 8 WCAG-compliant themes that adapt to itinerary content
- 💬 **AI Chat Interface** - Real-time conversation with travel planning AI
- 🗺️ **Dynamic Itineraries** - Visual day-by-day trip plans with cost breakdowns
- 🔐 **Dev Mode Authentication** - Test without Firebase setup
- 📱 **Material 3 Design** - Modern, accessible UI components

## Quick Start

### Prerequisites

- Flutter SDK (>= 3.0.0)
- Backend API running (default: http://localhost:8000)

### Installation

```bash
# Install dependencies
flutter pub get

# Run on web
flutter run -d chrome

# Run on Windows desktop
flutter run -d windows

# Run on mobile (device/emulator must be connected)
flutter run
```

## Configuration

Edit `lib/config.dart` to change backend URL:

```dart
static const String baseUrl = 'http://localhost:8000';
```

## Authentication

### Dev Mode (Recommended for Testing)

1. On login screen, ensure "Developer Mode" toggle is ON
2. Enter any user ID (e.g., "alice", "bob", "test")
3. Click "Login"

Token format: `dev_user_<uid>`

### Firebase Mode (Optional)

To enable Firebase authentication:

1. Add Firebase configuration files
2. Set `firebaseEnabled = true` in `config.dart`
3. Uncomment Firebase code in `services/auth_service.dart`

## Screens

- **Splash** - Auth check and routing
- **Login** - Dev mode toggle + Firebase login
- **Signup** - Firebase registration (placeholder)
- **Chat** - AI travel planning conversation
- **Itinerary** - Latest generated trip plan (dynamic theming)
- **History** - Past itineraries list
- **Profile** - User preferences and settings

## Destination Theming

The app uses rule-based theming that adapts to destination categories:

| Category | Theme | Primary Color |
|----------|-------|---------------|
| beach | Ocean Blue | #0077BE |
| hill_country | Forest Green | #2E7D32 |
| nature | Earth Green | #388E3C |
| cultural | Heritage Warm | #D84315 |
| wildlife | Safari Brown | #6D4C41 |
| city | Urban Neutral | #424242 |
| adventure | Energy Orange | #E65100 |
| default | Neutral Blue | #1976D2 |

All themes are WCAG AA compliant with Material 3 compatibility.

## API Integration

The app communicates with the backend API using the following endpoints:

- `POST /api/conversations` - Create conversation
- `POST /api/messages` - Send message
- `GET /api/itineraries/me` - List itineraries
- `GET /api/users/me` - Get profile
- `PATCH /api/users/me` - Update profile

## Architecture

```
lib/
├── main.dart              # App entry point
├── config.dart            # Configuration
├── theme/                 # Theming system
├── services/              # Auth & API services
└── screens/               # UI screens
```

### State Management

Uses Provider for dependency injection and state management:

- `AuthService` - Authentication state
- `ApiService` - HTTP client with auto-auth headers

## Testing

See `WEEK_5_DEMO.md` for comprehensive testing checklist.

Quick test:
1. Run app with dev mode
2. Login as "test"
3. Send chat message: "5 days in Sri Lanka, budget 200000"
4. View generated itinerary
5. Check theme adaptation

## Academic Notes

### Why Dev Mode?
- No Firebase infrastructure required for demos
- Deterministic testing (same UID = same user)
- Transparent authentication flow

### Why Rule-Based Theming?
- Consistent and predictable
- Accessible (WCAG compliant)
- Easy to justify academically

## Dependencies

```yaml
dependencies:
  firebase_core: ^2.24.2
  firebase_auth: ^4.16.0
  http: ^1.1.2
  provider: ^6.1.1
  shared_preferences: ^2.2.2
  intl: ^0.18.1
```

## Troubleshooting

**App shows connection error:**
- Verify backend is running on http://localhost:8000
- Check `lib/config.dart` for correct URL

**Firebase error on login:**
- Use Dev Mode for testing
- Firebase not required for Week 5 demo

**Theme not changing:**
- Themes only apply to itinerary screens
- Chat and other screens use default theme

## Next Steps

Week 6 will add:
- Real-time itinerary refinement
- Map integration
- Offline support
- Push notifications

---

**Status:** Week 5 COMPLETE ✅
