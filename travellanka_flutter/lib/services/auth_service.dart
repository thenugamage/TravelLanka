import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';

class AuthService {
  static const _kToken = 'auth_token';
  static const _kEmail = 'user_email';
  static const _kName = 'user_name';

  static final _googleSignIn = GoogleSignIn();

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

  static Future<bool> isLoggedIn() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  static Future<void> logout() async {
    final p = await SharedPreferences.getInstance();
    await p.remove(_kToken);
    await p.remove(_kEmail);
    await p.remove(_kName);
    try { await _googleSignIn.signOut(); } catch (_) {}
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

  // ── Google Sign-In ────────────────────────────────────────────────────────

  static Future<void> signInWithGoogle() async {
    final account = await _googleSignIn.signIn();
    if (account == null) {
      throw Exception('Google sign-in was cancelled.');
    }

    final auth = await account.authentication;
    final idToken = auth.idToken;
    if (idToken == null) {
      throw Exception('Could not retrieve Google ID token.');
    }

    final tokenData = await ApiService.googleLogin(idToken: idToken);
    final token = tokenData['access_token'] as String;
    await saveToken(token);

    final user = await ApiService.getMe(token);
    await saveUserInfo(
      email: user['email'] as String,
      name: (user['full_name'] ?? user['email']) as String,
    );
  }
}
