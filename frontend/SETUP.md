# Flutter Project Setup Commands

## Prerequisites Check

```bash
# Verify Flutter installation
flutter --version
# Should show Flutter 3.0.0 or higher

# Check available devices
flutter devices
```

---

## Setup Steps (Windows)

### 1. Navigate to Frontend Folder

```bash
# PowerShell or Git Bash
cd "d:\3rd year\Individual Project\TravelLanka\frontend"
```

### 2. Get Dependencies

```bash
flutter pub get
```

Expected output:
```
Running "flutter pub get" in frontend...
Resolving dependencies... (X.Xs)
+ firebase_core 2.24.2
+ firebase_auth 4.16.0
+ http 1.1.2
+ provider 6.1.1
+ shared_preferences 2.2.2
+ intl 0.18.1
...
Got dependencies!
```

### 3. Verify No Issues

```bash
flutter doctor
```

### 4. Run the App

**Option A: Web (Recommended for Demo)**
```bash
flutter run -d chrome
```

**Option B: Windows Desktop**
```bash
flutter run -d windows
```

**Option C: Connected Android Device**
```bash
# Connect phone via USB with USB debugging enabled
flutter run
```

**Option D: Android Emulator**
```bash
# Start emulator first, then:
flutter run
```

---

## Expected Result

```
Launching lib\main.dart on Chrome in debug mode...
Building application for the web...                          15.7s
Attempting to serve the app from localhost:XXXXX...
lib\main.dart is being served at http://localhost:XXXXX

Chrome (web-javascript) • Web Server • web-server • 

Flutter run key commands.
r Hot reload. 🔥🔥🔥
R Hot restart.
h List all available interactive commands.
d Detach (terminate "flutter run" but leave application running).
c Clear the screen
q Quit (terminate the application on the device).

💪 Running with sound null safety 💪

An Observatory debugger and profiler on Chrome is available at: http://127.0.0.1:XXXXX
The Flutter DevTools debugger and profiler on Chrome is available at: http://127.0.0.1:XXXXX
```

App should open in Chrome showing TravelLanka splash screen, then login screen.

---

## Troubleshooting

### Error: "flutter: command not found"
```bash
# Add Flutter to PATH
# Edit environment variables and add Flutter bin directory
```

### Error: "Could not resolve dependencies"
```bash
# Clear pub cache
flutter pub cache repair
flutter pub get
```

### Error: "No devices found"
```bash
# For web:
flutter config --enable-web

# For Windows desktop:
flutter config --enable-windows-desktop

# Then run flutter devices again
```

### Error: "Failed to build"
```bash
# Clean and rebuild
flutter clean
flutter pub get
flutter run -d chrome
```

---

## Hot Reload During Development

While app is running:
- Press `r` for hot reload (instant code changes)
- Press `R` for hot restart (full app restart)
- Press `q` to quit

---

## Backend Must Be Running

**Before running frontend, start backend:**

```bash
# In separate terminal
cd "d:\3rd year\Individual Project\TravelLanka"
python backend/main.py
```

Verify backend at: http://localhost:8000/health

---

## Next: Test the App

See `WEEK_5_DEMO.md` for comprehensive testing checklist.

**Quick test:**
1. Login with dev mode: UID "test"
2. Chat: "5 days in Sri Lanka, budget 200000"
3. View generated itinerary
4. Check theme adaptation
