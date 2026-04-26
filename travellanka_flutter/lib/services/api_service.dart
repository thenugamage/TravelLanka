import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, {this.statusCode});
  @override
  String toString() => message;
}

class ApiService {
  static const _base = AppConfig.baseUrl;

  static Map<String, String> _jsonHeaders() =>
      {'Content-Type': 'application/json'};

  static Map<String, String> _authHeaders(String token) => {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  static dynamic _parse(http.Response res) {
    final body = jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) return body;
    final detail = body is Map ? (body['detail'] ?? 'Request failed') : 'Request failed';
    throw ApiException(detail.toString(), statusCode: res.statusCode);
  }

  // ── Auth ──────────────────────────────────────────────────────────────────

  /// POST /auth/register  →  UserOut
  static Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String fullName,
  }) async {
    final res = await http
        .post(
          Uri.parse('$_base/auth/register'),
          headers: _jsonHeaders(),
          body: jsonEncode({
            'email': email,
            'password': password,
            'full_name': fullName,
          }),
        )
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  /// POST /auth/login  →  Token { access_token, token_type }
  /// Backend uses OAuth2PasswordRequestForm (form-encoded, field "username").
  static Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    final res = await http
        .post(
          Uri.parse('$_base/auth/login'),
          headers: {'Content-Type': 'application/x-www-form-urlencoded'},
          body: {'username': email, 'password': password},
        )
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  /// GET /auth/me  →  UserOut
  static Future<Map<String, dynamic>> getMe(String token) async {
    final res = await http
        .get(Uri.parse('$_base/auth/me'), headers: _authHeaders(token))
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  /// POST /auth/google  →  Token { access_token, token_type }
  static Future<Map<String, dynamic>> googleLogin({
    required String idToken,
  }) async {
    final res = await http
        .post(
          Uri.parse('$_base/auth/google'),
          headers: _jsonHeaders(),
          body: jsonEncode({'id_token': idToken}),
        )
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  // ── Health ────────────────────────────────────────────────────────────────

  static Future<bool> ping() async {
    try {
      final res = await http
          .get(Uri.parse('$_base/health'))
          .timeout(const Duration(seconds: 5));
      return res.statusCode == 200;
    } catch (_) {
      return false;
    }
  }
}
