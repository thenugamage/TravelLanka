import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';

class AuthService {
  static const _kToken = 'auth_token';
  static const _kEmail = 'user_email';
  static const _kName = 'user_name';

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
  }

  // ── API wrappers ──────────────────────────────────────────────────────────

  /// Registers a new user. Returns UserOut on success.
  static Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String fullName,
  }) =>
      ApiService.register(email: email, password: password, fullName: fullName);

  /// Logs in and persists the token + user info locally.
  static Future<void> loginAndSave({
    required String email,
    required String password,
  }) async {
    final tokenData = await ApiService.login(email: email, password: password);
    final token = tokenData['access_token'] as String;
    await saveToken(token);

    // Fetch user profile to get the display name
    final user = await ApiService.getMe(token);
    await saveUserInfo(
      email: user['email'] as String,
      name: (user['full_name'] ?? user['email']) as String,
    );
  }
}
