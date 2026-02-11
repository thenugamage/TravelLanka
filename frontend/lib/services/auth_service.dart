/// Authentication Service
///
/// Handles both Firebase authentication and Dev Mode.
/// ACADEMIC NOTE: Dev mode allows testing without Firebase setup.
library;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';

// Import Firebase only if enabled
// For dev mode, we skip Firebase entirely
// import 'package:firebase_auth/firebase_auth.dart';

class AuthService extends ChangeNotifier {
  static const String _tokenKey = 'auth_token';
  static const String _devModeKey = 'dev_mode_enabled';
  static const String _devUidKey = 'dev_uid';

  String? _token;
  bool _isDevMode = false;
  String? _devUid;

  AuthService() {
    _loadState();
  }

  /// Load saved state
  Future<void> _loadState() async {
    final prefs = await SharedPreferences.getInstance();
    _isDevMode = prefs.getBool(_devModeKey) ?? false;
    _devUid = prefs.getString(_devUidKey);

    if (_isDevMode && _devUid != null) {
      _token = 'dev_user_$_devUid';
    }

    notifyListeners();
  }

  /// Check if user is authenticated
  bool get isAuthenticated => _token != null;

  /// Get current token
  Future<String?> getToken() async {
    return _token;
  }

  /// Check if in dev mode
  bool get isDevMode => _isDevMode;

  /// Get dev UID
  String? get devUid => _devUid;

  /// Login with Dev Mode
  Future<void> loginDevMode(String uid) async {
    _isDevMode = true;
    _devUid = uid;
    _token = 'dev_user_$uid';

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_devModeKey, true);
    await prefs.setString(_devUidKey, uid);

    notifyListeners();
  }

  /// Login with Firebase (placeholder - requires Firebase setup)
  Future<void> loginWithFirebase(String email, String password) async {
    if (!AppConfig.firebaseEnabled) {
      throw Exception('Firebase not configured. Use Dev Mode instead.');
    }

    // Firebase login would go here
    // final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
    //   email: email,
    //   password: password,
    // );
    // final idToken = await credential.user?.getIdToken();
    // _token = idToken;

    // For now, throw error to guide user to dev mode
    throw Exception('Firebase auth not implemented yet. Please use Dev Mode.');
  }

  /// Signup with Firebase (placeholder)
  Future<void> signupWithFirebase(String email, String password) async {
    if (!AppConfig.firebaseEnabled) {
      throw Exception('Firebase not configured. Use Dev Mode instead.');
    }

    throw Exception('Firebase auth not implemented yet. Please use Dev Mode.');
  }

  /// Logout
  Future<void> logout() async {
    _token = null;
    _isDevMode = false;
    _devUid = null;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_devModeKey);
    await prefs.remove(_devUidKey);

    notifyListeners();
  }

  /// Switch to Firebase mode (from dev mode)
  Future<void> switchToFirebaseMode() async {
    if (_isDevMode) {
      await logout();
    }
    notifyListeners();
  }
}
