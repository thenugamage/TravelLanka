import 'dart:async';
import 'dart:convert';
import 'dart:io';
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

  /// Retry [fn] up to [maxAttempts] times on transient connection errors
  /// (SocketException, TimeoutException). API-level errors (ApiException) are
  /// rethrown immediately without retrying.
  static Future<T> _withRetry<T>(
    Future<T> Function() fn, {
    int maxAttempts = 3,
    Duration delay = const Duration(milliseconds: 600),
  }) async {
    for (int attempt = 1; attempt <= maxAttempts; attempt++) {
      try {
        return await fn();
      } on ApiException {
        rethrow; // logic errors — don't retry
      } on SocketException {
        if (attempt == maxAttempts) rethrow;
        await Future<void>.delayed(delay * attempt);
      } on TimeoutException {
        if (attempt == maxAttempts) rethrow;
        await Future<void>.delayed(delay * attempt);
      }
    }
    throw StateError('_withRetry exhausted — should not reach here');
  }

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
    final rawDetail = body is Map ? body['detail'] : null;
    String detail;
    if (rawDetail is List && rawDetail.isNotEmpty) {
      final first = rawDetail.first;
      detail = first is Map
          ? (first['msg']?.toString() ?? 'Validation error')
          : first.toString();
    } else {
      detail = rawDetail?.toString() ?? 'Request failed';
    }
    throw ApiException(detail, statusCode: res.statusCode);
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

  /// POST /auth/send-email-otp  — generates and emails a 6-digit code
  static Future<void> sendEmailOtp({required String email}) async {
    final res = await http
        .post(
          Uri.parse('$_base/auth/send-email-otp'),
          headers: _jsonHeaders(),
          body: jsonEncode({'email': email}),
        )
        .timeout(const Duration(seconds: 20));
    _parse(res);
  }

  /// POST /auth/verify-email-otp  — validates the 6-digit code
  static Future<void> verifyEmailOtp({
    required String email,
    required String code,
  }) async {
    final res = await http
        .post(
          Uri.parse('$_base/auth/verify-email-otp'),
          headers: _jsonHeaders(),
          body: jsonEncode({'email': email, 'code': code}),
        )
        .timeout(const Duration(seconds: 15));
    _parse(res);
  }

  /// GET /auth/me  →  UserOut
  static Future<Map<String, dynamic>> getMe(String token) async {
    final res = await http
        .get(Uri.parse('$_base/auth/me'), headers: _authHeaders(token))
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  /// PATCH /auth/me  →  UserOut
  static Future<Map<String, dynamic>> updateMe(
    Map<String, dynamic> body, {
    required String token,
  }) async {
    final res = await http
        .patch(
          Uri.parse('$_base/auth/me'),
          headers: _authHeaders(token),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  /// DELETE /auth/me  →  204
  static Future<void> deleteMe({required String token}) async {
    final res = await http
        .delete(Uri.parse('$_base/auth/me'), headers: _authHeaders(token))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 204) _parse(res); // throws ApiException on error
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
        .timeout(const Duration(seconds: 90));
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
        .timeout(const Duration(seconds: 90));
    return _parse(res) as Map<String, dynamic>;
  }

  /// POST /itinerary/generate-save  →  SavedItineraryDetail
  static Future<Map<String, dynamic>> generateAndSave(
    Map<String, dynamic> params, {
    String? token,
  }) async {
    final res = await http
        .post(
          Uri.parse('$_base/itinerary/generate-save'),
          headers: token != null ? _authHeaders(token) : _jsonHeaders(),
          body: jsonEncode(params),
        )
        .timeout(const Duration(seconds: 60));
    return _parse(res) as Map<String, dynamic>;
  }

  /// POST /itinerary/save-current  →  SavedItineraryDetail
  static Future<Map<String, dynamic>> saveCurrentItinerary(
    Map<String, dynamic> params, {
    String? token,
  }) async {
    final res = await http
        .post(
          Uri.parse('$_base/itinerary/save-current'),
          headers: token != null ? _authHeaders(token) : _jsonHeaders(),
          body: jsonEncode(params),
        )
        .timeout(const Duration(seconds: 30));
    return _parse(res) as Map<String, dynamic>;
  }

  /// GET /itinerary/active  →  active session map, or null if none exists
  static Future<Map<String, dynamic>?> getActiveTrip({
    required String token,
  }) async {
    final res = await http
        .get(
          Uri.parse('$_base/itinerary/active'),
          headers: _authHeaders(token),
        )
        .timeout(const Duration(seconds: 10));
    if (res.statusCode == 404) return null;
    return _parse(res) as Map<String, dynamic>;
  }

  /// PUT /itinerary/active  →  upsert the user's active trip session
  static Future<void> saveActiveTrip({
    required Map<String, dynamic> data,
    required String token,
  }) async {
    await http
        .put(
          Uri.parse('$_base/itinerary/active'),
          headers: _authHeaders(token),
          body: jsonEncode(data),
        )
        .timeout(const Duration(seconds: 15));
  }

  /// DELETE /itinerary/active  →  mark active trip as completed / cleared
  static Future<void> clearActiveTrip({required String token}) async {
    await http
        .delete(
          Uri.parse('$_base/itinerary/active'),
          headers: _authHeaders(token),
        )
        .timeout(const Duration(seconds: 10));
  }

  /// GET /itinerary/saved  →  `List<SavedItinerarySummary>`
  static Future<List<dynamic>> getSavedItineraries({String? token}) async {
    final res = await http
        .get(
          Uri.parse('$_base/itinerary/saved'),
          headers: token != null ? _authHeaders(token) : _jsonHeaders(),
        )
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
  static Future<Map<String, dynamic>> getSavedItinerary(int id, {String? token}) async {
    final res = await http
        .get(
          Uri.parse('$_base/itinerary/saved/$id'),
          headers: token != null ? _authHeaders(token) : _jsonHeaders(),
        )
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  // ── Day Out ───────────────────────────────────────────────────────────────

  /// POST /dayout/generate  →  DayOutPlan (direct generation from a complete profile)
  static Future<Map<String, dynamic>> generateDayoutPlan(
    Map<String, dynamic> profile,
  ) async {
    final res = await http
        .post(
          Uri.parse('$_base/dayout/generate'),
          headers: _jsonHeaders(),
          body: jsonEncode(profile),
        )
        .timeout(const Duration(seconds: 60));
    return _parse(res) as Map<String, dynamic>;
  }

  /// GET /dayout/active  →  active day out session map, or null if none exists
  static Future<Map<String, dynamic>?> getActiveDayOut({
    required String token,
  }) async {
    final res = await http
        .get(
          Uri.parse('$_base/dayout/active'),
          headers: _authHeaders(token),
        )
        .timeout(const Duration(seconds: 10));
    if (res.statusCode == 404) return null;
    return _parse(res) as Map<String, dynamic>;
  }

  /// PUT /dayout/active  →  upsert the user's active day out session
  static Future<void> saveActiveDayOut({
    required Map<String, dynamic> data,
    required String token,
  }) async {
    await http
        .put(
          Uri.parse('$_base/dayout/active'),
          headers: _authHeaders(token),
          body: jsonEncode(data),
        )
        .timeout(const Duration(seconds: 15));
  }

  /// DELETE /dayout/active  →  mark active day out as ended / cleared
  static Future<void> clearActiveDayOut({required String token}) async {
    await http
        .delete(
          Uri.parse('$_base/dayout/active'),
          headers: _authHeaders(token),
        )
        .timeout(const Duration(seconds: 10));
  }

  /// POST /dayout/chat  →  DayOutChatResponse
  static Future<Map<String, dynamic>> sendDayOutChatMessage({
    required String message,
    required List<Map<String, dynamic>> history,
    Map<String, dynamic>? currentPlan,
    Map<String, dynamic>? profile,
  }) async {
    final res = await http
        .post(
          Uri.parse('$_base/dayout/chat'),
          headers: _jsonHeaders(),
          body: jsonEncode({
            'message': message,
            'history': history,
            'current_plan': ?currentPlan,
            'profile': ?profile,
          }),
        )
        .timeout(const Duration(seconds: 60));
    return _parse(res) as Map<String, dynamic>;
  }

  // ── Places & Discovery ───────────────────────────────────────────────────

  /// GET /places/nearby  →  NearbyPlacesResponse
  static Future<Map<String, dynamic>> getNearbyPlaces({
    required double lat,
    required double lng,
    int radius = 3000,
    double minRating = 4.0,
  }) async {
    final uri = Uri.parse('$_base/places/nearby').replace(queryParameters: {
      'lat': lat.toString(),
      'lng': lng.toString(),
      'radius': radius.toString(),
      'min_rating': minRating.toString(),
    });
    final res = await http
        .get(uri, headers: _jsonHeaders())
        .timeout(const Duration(seconds: 20));
    return _parse(res) as Map<String, dynamic>;
  }

  /// GET http://10.0.2.2:8001/location
  /// Calls the host-side location server (tools/location_server.py) which
  /// runs on Windows and does a WiFi scan → Google Geolocation API call.
  /// Separate from Docker — must be running: python tools/location_server.py
  static Future<Map<String, dynamic>?> getLaptopLocation() async {
    try {
      return await _withRetry(() async {
        final res = await http
            .get(Uri.parse('http://10.0.2.2:8001/location'))
            .timeout(const Duration(seconds: 18));
        if (res.statusCode == 200) {
          return jsonDecode(res.body) as Map<String, dynamic>;
        }
        return null;
      });
    } catch (_) {
      return null;
    }
  }

  /// GET /places/here  →  {found, name?, type?}
  /// Returns the venue the user is physically at (100 m radius search).
  /// Returns null when no venue is found or on network error.
  static Future<Map<String, dynamic>?> getVenueHere({
    required double lat,
    required double lng,
  }) async {
    final uri = Uri.parse('$_base/places/here').replace(queryParameters: {
      'lat': lat.toString(),
      'lng': lng.toString(),
    });
    try {
      final res = await http
          .get(uri, headers: _jsonHeaders())
          .timeout(const Duration(seconds: 8));
      final data = _parse(res) as Map<String, dynamic>;
      return data['found'] == true ? data : null;
    } catch (_) {
      return null;
    }
  }

  /// GET /places/details/{place_id}  →  PlaceDetailsResponse
  static Future<Map<String, dynamic>> getPlaceDetails(String placeId) async {
    final res = await http
        .get(Uri.parse('$_base/places/details/$placeId'), headers: _jsonHeaders())
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  /// GET /places/distance  →  DistanceResponse
  static Future<Map<String, dynamic>> getPlaceDistance({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
    String mode = 'driving',
  }) async {
    final uri = Uri.parse('$_base/places/distance').replace(queryParameters: {
      'origin_lat': originLat.toString(),
      'origin_lng': originLng.toString(),
      'dest_lat': destLat.toString(),
      'dest_lng': destLng.toString(),
      'mode': mode,
    });
    final res = await http
        .get(uri, headers: _jsonHeaders())
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  /// GET /places/weather  →  WeatherResponse
  static Future<Map<String, dynamic>> getWeather({
    required double lat,
    required double lng,
  }) async {
    final uri = Uri.parse('$_base/places/weather').replace(queryParameters: {
      'lat': lat.toString(),
      'lng': lng.toString(),
    });
    final res = await http
        .get(uri, headers: _jsonHeaders())
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  /// POST /places/smart-planner  →  SmartPlannerResponse
  static Future<Map<String, dynamic>> getSmartDayPlan({
    required double lat,
    required double lng,
    double maxTravelHours = 6.0,
  }) async {
    final res = await http
        .post(
          Uri.parse('$_base/places/smart-planner'),
          headers: _jsonHeaders(),
          body: jsonEncode({
            'lat': lat,
            'lng': lng,
            'max_travel_hours': maxTravelHours,
          }),
        )
        .timeout(const Duration(seconds: 30));
    return _parse(res) as Map<String, dynamic>;
  }

  /// POST /places/trip-distance  →  TripDistanceResponse (includes route_polyline)
  static Future<Map<String, dynamic>> getTripDistance(
    List<Map<String, dynamic>> locations,
  ) async {
    final res = await http
        .post(
          Uri.parse('$_base/places/trip-distance'),
          headers: _jsonHeaders(),
          body: jsonEncode({'locations': locations}),
        )
        .timeout(const Duration(seconds: 20));
    return _parse(res) as Map<String, dynamic>;
  }

  /// GET /places/directions  →  DirectionsResponse
  ///
  /// Returns encoded polyline + distance/duration.
  /// Use [mode] = 'transit' to get step-by-step bus/train info.
  static Future<Map<String, dynamic>> getDirections({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
    String mode = 'driving',
  }) async {
    final uri = Uri.parse('$_base/places/directions').replace(queryParameters: {
      'origin_lat': originLat.toString(),
      'origin_lng': originLng.toString(),
      'dest_lat': destLat.toString(),
      'dest_lng': destLng.toString(),
      'mode': mode,
    });
    final res = await http
        .get(uri, headers: _jsonHeaders())
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  // ── Transport Comparison ─────────────────────────────────────────────────

  /// GET /transport-edges/compare  →  TransportComparisonOut
  static Future<Map<String, dynamic>> getTransportComparison({
    required String fromName,
    required String toName,
  }) async {
    final uri = Uri.parse('$_base/transport-edges/compare').replace(
      queryParameters: {'from_name': fromName, 'to_name': toName},
    );
    final res = await http
        .get(uri, headers: _jsonHeaders())
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  // ── Bus Schedules ─────────────────────────────────────────────────────────

  /// GET /bus-schedules  →  { count, schedules, reversed_available }
  static Future<Map<String, dynamic>> getBusSchedules({
    required String fromCity,
    required String toCity,
  }) async {
    final uri = Uri.parse('$_base/bus-schedules').replace(
      queryParameters: {'from_city': fromCity, 'to_city': toCity},
    );
    final res = await http
        .get(uri, headers: _jsonHeaders())
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  // ── User Preferences ─────────────────────────────────────────────────────

  /// GET /auth/me/preferences  →  UserPreferences
  static Future<Map<String, dynamic>> getPreferences({required String token}) async {
    final res = await http
        .get(Uri.parse('$_base/auth/me/preferences'), headers: _authHeaders(token))
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  /// PATCH /auth/me/preferences  →  UserPreferences
  static Future<Map<String, dynamic>> updatePreferences(
    Map<String, dynamic> body, {
    required String token,
  }) async {
    final res = await http
        .patch(
          Uri.parse('$_base/auth/me/preferences'),
          headers: _authHeaders(token),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  // ── POI (DB-backed, zero Google cost) ────────────────────────────────────

  /// GET /poi/nearby  →  { total, places: [PlaceOut] }
  /// Queries the local places DB — no Google API call, instant, free.
  static Future<Map<String, dynamic>> getPOINearby({
    required double lat,
    required double lng,
    double radius = 3.0,
    String? category,
    String? subcategory,
    double minRating = 0.0,
    int limit = 200,
  }) async {
    final params = <String, String>{
      'lat': lat.toString(),
      'lng': lng.toString(),
      'radius': radius.toString(),
      'min_rating': minRating.toString(),
      'limit': limit.toString(),
    };
    if (category != null) params['category'] = category;
    if (subcategory != null) params['subcategory'] = subcategory;
    final uri = Uri.parse('$_base/poi/nearby').replace(queryParameters: params);
    final res = await http
        .get(uri, headers: _jsonHeaders())
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  /// GET /poi/search  →  { total, places: [PlaceOut] }
  static Future<Map<String, dynamic>> searchPOI({
    required String query,
    double? lat,
    double? lng,
    double radius = 10.0,
    String? category,
    int limit = 30,
  }) async {
    final params = <String, String>{
      'q': query,
      'radius': radius.toString(),
      'limit': limit.toString(),
    };
    if (lat != null) params['lat'] = lat.toString();
    if (lng != null) params['lng'] = lng.toString();
    if (category != null) params['category'] = category;
    final uri = Uri.parse('$_base/poi/search').replace(queryParameters: params);
    final res = await http
        .get(uri, headers: _jsonHeaders())
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  /// GET /poi/categories  →  { categories: [...], total_places: N }
  static Future<Map<String, dynamic>> getPOICategories() async {
    final res = await http
        .get(Uri.parse('$_base/poi/categories'), headers: _jsonHeaders())
        .timeout(const Duration(seconds: 10));
    return _parse(res) as Map<String, dynamic>;
  }

  // ── Tourism News ──────────────────────────────────────────────────────────

  /// GET /news/tourism  →  NewsResponse { items: [...], scraped_at, cached }
  /// Returns up to 10 SLTDA tourism news items scraped live (30-min server cache).
  static Future<List<Map<String, dynamic>>> getNewsItems() async {
    final res = await http
        .get(Uri.parse('$_base/news/tourism'))
        .timeout(const Duration(seconds: 25));
    final data = _parse(res) as Map<String, dynamic>;
    return (data['items'] as List<dynamic>)
        .cast<Map<String, dynamic>>();
  }

  // ── Fuel Prices ───────────────────────────────────────────────────────────

  /// GET /fuel/prices  →  FuelPricesResponse
  /// Returns current petrol and diesel prices in LKR per litre (6-hour server cache).
  static Future<Map<String, dynamic>> getFuelPrices() async {
    final res = await http
        .get(Uri.parse('$_base/fuel/prices'))
        .timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }

  // ── Emergency ─────────────────────────────────────────────────────────────

  /// GET /emergency/nearby  →  EmergencyNearbyResponse
  /// Returns nearby hospitals, pharmacies, and police sorted by distance.
  static Future<Map<String, dynamic>> getEmergencyNearby({
    required double lat,
    required double lng,
    int radius = 5000,
  }) async {
    final uri = Uri.parse('$_base/emergency/nearby').replace(queryParameters: {
      'lat': lat.toString(),
      'lng': lng.toString(),
      'radius': radius.toString(),
    });
    final res = await http
        .get(uri, headers: _jsonHeaders())
        .timeout(const Duration(seconds: 20));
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

  static Future<Map<String, dynamic>> getPlaceInfo(String destination) async {
    final uri = Uri.parse('$_base/itinerary/place-info')
        .replace(queryParameters: {'destination': destination});
    final res = await http.get(uri).timeout(const Duration(seconds: 15));
    return _parse(res) as Map<String, dynamic>;
  }
}
