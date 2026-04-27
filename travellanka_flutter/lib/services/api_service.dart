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

  static Map<String, String> _jsonHeaders() => {
    'Content-Type': 'application/json',
  };

  static Map<String, String> _authHeaders(String token) => {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer $token',
  };

  static dynamic _parse(http.Response res) {
    dynamic body;
    try {
      body = jsonDecode(res.body);
    } catch (_) {
      // Backend returned non-JSON (e.g. HTML 500 page — container needs rebuild)
      throw ApiException(
        'Server error (${res.statusCode}). Rebuild the backend container.',
        statusCode: res.statusCode,
      );
    }
    if (res.statusCode >= 200 && res.statusCode < 300) return body;
    final detail = body is Map
        ? (body['detail'] ?? 'Request failed')
        : 'Request failed';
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

  /// POST /itinerary/chat  →  ChatResponse
  static Future<Map<String, dynamic>> sendChatMessage({
    required String message,
    required List<Map<String, dynamic>> history,
    Map<String, dynamic>? currentItinerary,
    Map<String, dynamic>? userProfile,
  }) async {
    final res = await http
        .post(
          Uri.parse('$_base/itinerary/chat'),
          headers: _jsonHeaders(),
          body: jsonEncode({
            'message': message,
            'history': history,
            'current_itinerary': ?currentItinerary,
            'user_profile': ?userProfile,
          }),
        )
        .timeout(const Duration(seconds: 45));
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

  // ── Itinerary ─────────────────────────────────────────────────────────────

  /// POST /itinerary/generate  →  GenerateItineraryResponse
  static Future<Map<String, dynamic>> generateItinerary(
    Map<String, dynamic> params,
  ) async {
    final res = await http
        .post(
          Uri.parse('$_base/itinerary/generate'),
          headers: _jsonHeaders(),
          body: jsonEncode(params),
        )
        .timeout(const Duration(seconds: 60));
    return _parse(res) as Map<String, dynamic>;
  }

  /// POST /itinerary/generate-save  →  SavedItineraryDetail
  static Future<Map<String, dynamic>> generateAndSave(
    Map<String, dynamic> params,
  ) async {
    final res = await http
        .post(
          Uri.parse('$_base/itinerary/generate-save'),
          headers: _jsonHeaders(),
          body: jsonEncode(params),
        )
        .timeout(const Duration(seconds: 60));
    return _parse(res) as Map<String, dynamic>;
  }

  /// GET /itinerary/saved  →  `List<SavedItinerarySummary>`
  static Future<List<dynamic>> getSavedItineraries() async {
    final res = await http
        .get(Uri.parse('$_base/itinerary/saved'), headers: _jsonHeaders())
        .timeout(const Duration(seconds: 15));
    return _parse(res) as List<dynamic>;
  }

  // ── Destinations ──────────────────────────────────────────────────────────

  /// GET /destinations  →  `List<DestinationOut>`
  static Future<List<dynamic>> getDestinations() async {
    final res = await http
        .get(Uri.parse('$_base/destinations'), headers: _jsonHeaders())
        .timeout(const Duration(seconds: 15));
    return _parse(res) as List<dynamic>;
  }

  /// GET /destinations/{id}/attractions  →  `List<AttractionOut>`
  static Future<List<dynamic>> getAttractions(int destinationId) async {
    final res = await http
        .get(
          Uri.parse('$_base/destinations/$destinationId/attractions'),
          headers: _jsonHeaders(),
        )
        .timeout(const Duration(seconds: 15));
    return _parse(res) as List<dynamic>;
  }

  /// GET /itinerary/saved/{id}  →  SavedItineraryDetail
  static Future<Map<String, dynamic>> getSavedItinerary(int id) async {
    final res = await http
        .get(Uri.parse('$_base/itinerary/saved/$id'), headers: _jsonHeaders())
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
