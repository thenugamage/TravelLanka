import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';
import 'preferences_service.dart';

class AuthService {
  static const _kToken = 'auth_token';
  static const _kEmail = 'user_email';
  static const _kName  = 'user_name';

  // The web client ID (client_type: 3) from google-services.json.
  // Required on Android to obtain an id_token for backend verification.
  static final _googleSignIn = GoogleSignIn(
    serverClientId:
        '799543365833-q29ir9813p5oi18gfr91us4vi27ashmv.apps.googleusercontent.com',
  );

  // ── Token persistence ─────────────────────────────────────────────────────

  static Future<void> saveToken(String token) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kToken, token);
  }

  static Future<String?> getToken() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_kToken);
  }

  static Future<void> saveUserInfo({
    required String email,
    required String name,
  }) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kEmail, email);
    await p.setString(_kName, name);
  }

  static Future<String> getUserName() async {
    final p = await SharedPreferences.getInstance();
    return p.getString(_kName) ?? p.getString(_kEmail) ?? 'Traveller';
  }

  static bool _isExpired(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return true;
      var payload = parts[1].replaceAll('-', '+').replaceAll('_', '/');
      switch (payload.length % 4) {
        case 2: payload += '==';
        case 3: payload += '=';
      }
      final data = jsonDecode(
        utf8.decode(base64Decode(payload)),
      ) as Map<String, dynamic>;
      final exp = data['exp'] as int?;
      if (exp == null) return false;
      return DateTime.now().millisecondsSinceEpoch >= exp * 1000;
    } catch (_) {
      return true;
    }
  }

  static Future<bool> isLoggedIn() async {
    final token = await getToken();
    if (token == null || token.isEmpty) return false;
    if (_isExpired(token)) {
      await logout();
      return false;
    }
    return true;
  }

  static Future<void> logout() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_kToken);
    await p.remove(_kEmail);
    await p.remove(_kName);
    try { await _googleSignIn.signOut(); } catch (_) {}
    await PreferencesService.instance.clear();
  }

  // ── Email / Password ──────────────────────────────────────────────────────

  static Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String fullName,
  }) =>
      ApiService.register(email: email, password: password, fullName: fullName);

  static Future<void> loginAndSave({
    required String email,
    required String password,
  }) async {
    final tokenData = await ApiService.login(email: email, password: password);
    final token = tokenData['access_token'] as String;
    await saveToken(token);

    final user = await ApiService.getMe(token);
    await saveUserInfo(
      email: user['email'] as String,
      name: (user['full_name'] ?? user['email']) as String,
    );
  }

  // ── Firebase — email verification only ───────────────────────────────────
  // Creates a temporary Firebase user solely to send a verification email.
  // The user is deleted from Firebase after backend registration completes,
  // so all permanent user data lives only in the backend database.

  static Future<void> registerWithFirebase({
    required String email,
    required String password,
  }) async {
    final cred = await FirebaseAuth.instance
        .createUserWithEmailAndPassword(email: email, password: password);
    await cred.user?.sendEmailVerification();
  }

  // ── Google Sign-In ────────────────────────────────────────────────────────
  // Uses google_sign_in directly. The Google ID token is validated by the
  // backend (/auth/google) and the user record lives only in the backend DB.

  static Future<void> signInWithGoogle() async {
    final account = await _googleSignIn.signIn();
    if (account == null) throw Exception('Google sign-in was cancelled.');

    final auth    = await account.authentication;
    final idToken = auth.idToken;
    if (idToken == null) throw Exception('Could not retrieve Google ID token.');

    final tokenData = await ApiService.googleLogin(idToken: idToken);
    final token = tokenData['access_token'] as String;
    await saveToken(token);

    final user = await ApiService.getMe(token);
    await saveUserInfo(
      email: user['email'] as String,
      name: (user['full_name'] ?? user['email']) as String,
    );
  }

  // ── Email OTP (backend SMTP) ──────────────────────────────────────────────

  static Future<void> sendEmailOtp({required String email}) =>
      ApiService.sendEmailOtp(email: email);

  static Future<void> verifyEmailOtp({
    required String email,
    required String code,
  }) =>
      ApiService.verifyEmailOtp(email: email, code: code);
}
