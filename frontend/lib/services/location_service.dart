import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';

// ── State ──────────────────────────────────────────────────────────────────────

enum LocationStatus { idle, requesting, located, error, denied, disabled }

class LocationState {
  final LocationStatus status;
  final Position? position;
  final String? nearestPlace;
  final String? error;

  const LocationState({
    this.status = LocationStatus.idle,
    this.position,
    this.nearestPlace,
    this.error,
  });

  bool get hasLocation => position != null;

  /// Human-readable display string, e.g. "Near Kandy" or "6.9271°N, 79.8612°E"
  String get displayName {
    if (nearestPlace != null) return 'Near $nearestPlace';
    if (position != null) {
      return '${position!.latitude.toStringAsFixed(4)}°N, '
          '${position!.longitude.toStringAsFixed(4)}°E';
    }
    return 'Location unknown';
  }

  /// Full string injected into AI chat messages.
  String get chatContext {
    if (position == null) return '';
    final coords =
        '${position!.latitude.toStringAsFixed(5)}, ${position!.longitude.toStringAsFixed(5)}';
    if (nearestPlace != null) {
      return '[My current location: near $nearestPlace ($coords)]';
    }
    return '[My current location: $coords]';
  }

  LocationState copyWith({
    LocationStatus? status,
    Position? position,
    String? nearestPlace,
    String? error,
  }) =>
      LocationState(
        status: status ?? this.status,
        position: position ?? this.position,
        nearestPlace: nearestPlace ?? this.nearestPlace,
        error: error ?? this.error,
      );
}

// ── Service ────────────────────────────────────────────────────────────────────

class LocationService extends ChangeNotifier {
  // Singleton
  static final LocationService instance = LocationService._();
  LocationService._();

  LocationState _state = const LocationState();
  LocationState get state => _state;

  StreamSubscription<Position>? _trackingSub;

  // ── Known Sri Lanka places for nearest-city lookup ────────────────────────
  static const _knownPlaces = [
    ('Colombo', 6.9271, 79.8612),
    ('Kandy', 7.2906, 80.6337),
    ('Galle', 6.0535, 80.2210),
    ('Negombo', 7.2083, 79.8358),
    ('Jaffna', 9.6615, 80.0255),
    ('Anuradhapura', 8.3114, 80.4037),
    ('Polonnaruwa', 7.9403, 81.0188),
    ('Sigiriya', 7.9570, 80.7603),
    ('Trincomalee', 8.5921, 81.2330),
    ('Batticaloa', 7.7167, 81.7000),
    ('Nuwara Eliya', 6.9497, 80.7891),
    ('Ella', 6.8667, 81.0466),
    ('Mirissa', 5.9490, 80.4716),
    ('Unawatuna', 6.0128, 80.2493),
    ('Dambulla', 7.8742, 80.6516),
    ('Matara', 5.9549, 80.5550),
  ];

  static const _nearThresholdKm = 25.0;

  // ── Persistence keys ──────────────────────────────────────────────────────
  static const _kLat = 'loc_lat';
  static const _kLng = 'loc_lng';
  static const _kPlace = 'loc_place';
  static const _kTimestamp = 'loc_timestamp';

  // Cache is valid for 30 minutes
  static const _cacheMaxAgeMs = 30 * 60 * 1000;

  // ── Init: restore last known position (only if cache is fresh) ────────────

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble(_kLat);
    final lng = prefs.getDouble(_kLng);
    final place = prefs.getString(_kPlace);
    final ts = prefs.getInt(_kTimestamp) ?? 0;

    if (lat == null || lng == null) return;

    final ageMs = DateTime.now().millisecondsSinceEpoch - ts;
    if (ageMs > _cacheMaxAgeMs) return; // stale — don't show outdated location

    final pos = Position(
      latitude: lat,
      longitude: lng,
      timestamp: DateTime.fromMillisecondsSinceEpoch(ts),
      accuracy: 50, // reasonable estimate for a recently cached fix
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
    _state = LocationState(
      status: LocationStatus.located,
      position: pos,
      nearestPlace: place,
    );
    notifyListeners();
  }

  // ── One-shot location fetch ────────────────────────────────────────────────

  Future<LocationState> getCurrentLocation() async {
    _setState(_state.copyWith(status: LocationStatus.requesting, error: null));

    // In debug builds the app runs on an Android emulator on the developer's
    // laptop. Ask the backend (same machine) for the real WiFi-based location.
    // Do NOT fall through to device GPS — the emulator GPS is always wrong.
    if (kDebugMode) {
      final data = await ApiService.getLaptopLocation();
      if (data != null) {
        final pos = Position(
          latitude:         (data['lat']      as num).toDouble(),
          longitude:        (data['lng']      as num).toDouble(),
          accuracy:         (data['accuracy'] as num).toDouble(),
          timestamp:        DateTime.now(),
          altitude:         0,
          altitudeAccuracy: 0,
          heading:          0,
          headingAccuracy:  0,
          speed:            0,
          speedAccuracy:    0,
        );
        return _applyPosition(pos);
      }
      // Backend returned null (503 / unreachable). Tell the developer clearly
      // instead of silently returning the emulator's fake default location.
      return _setError(
        'Could not get real location from backend.\n'
        'Enable Windows Location Services:\n'
        'Settings → Privacy & Security → Location → On',
        LocationStatus.error,
      );
    }

    // 1. Check if location services are enabled
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return _setError('Location services are disabled on this device.',
          LocationStatus.disabled);
    }

    // 2. Check / request permission
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return _setError(
            'Location permission denied.', LocationStatus.denied);
      }
    }
    if (permission == LocationPermission.deniedForever) {
      return _setError(
          'Location permission permanently denied. Enable it in Settings.',
          LocationStatus.denied);
    }

    // 3. Get position — try fresh GPS first, fall back to last known on timeout
    try {
      final locationSettings = defaultTargetPlatform == TargetPlatform.android
          ? AndroidSettings(
              accuracy: LocationAccuracy.high,
              forceLocationManager: false, // use Fused Location Provider
            )
          : const LocationSettings(accuracy: LocationAccuracy.high);

      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: locationSettings,
        ).timeout(const Duration(seconds: 20));
      } on TimeoutException {
        // GPS took too long — try the last known position instead
        pos = await Geolocator.getLastKnownPosition();
      }

      if (pos != null) return _applyPosition(pos);
      return _setError(
          'Could not determine your location. Please try again.',
          LocationStatus.error);
    } catch (e) {
      // Any other error — still try last known before giving up
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) return _applyPosition(last);
      } catch (_) {}
      return _setError(
          'Could not get location. Check GPS and try again.',
          LocationStatus.error);
    }
  }

  // ── Live tracking ──────────────────────────────────────────────────────────

  Future<void> startTracking() async {
    await stopTracking();
    final result = await getCurrentLocation();
    if (result.status != LocationStatus.located) return;

    _trackingSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 50, // update every 50 m moved
      ),
    ).listen(
      (pos) => _applyPosition(pos),
      onError: (_) {}, // ignore stream errors silently
    );
  }

  Future<void> stopTracking() async {
    await _trackingSub?.cancel();
    _trackingSub = null;
  }

  bool get isTracking => _trackingSub != null;

  // ── Internals ──────────────────────────────────────────────────────────────

  LocationState _applyPosition(Position pos) {
    final place = _resolveNearestPlace(pos.latitude, pos.longitude);
    final next = LocationState(
      status: LocationStatus.located,
      position: pos,
      nearestPlace: place,
    );
    _setState(next);
    _persist(pos, place);
    return next;
  }

  LocationState _setError(String msg, LocationStatus status) {
    final next = _state.copyWith(status: status, error: msg);
    _setState(next);
    return next;
  }

  void _setState(LocationState s) {
    _state = s;
    notifyListeners();
  }

  // ── Nearest place (haversine) ──────────────────────────────────────────────

  String? _resolveNearestPlace(double lat, double lng) {
    double minDist = double.infinity;
    String? nearest;
    for (final (name, pLat, pLng) in _knownPlaces) {
      final d = _haversineKm(lat, lng, pLat, pLng);
      if (d < minDist) {
        minDist = d;
        nearest = name;
      }
    }
    return minDist <= _nearThresholdKm ? nearest : null;
  }

  static double _haversineKm(
      double lat1, double lng1, double lat2, double lng2) {
    const r = 6371.0;
    final dLat = _deg2rad(lat2 - lat1);
    final dLng = _deg2rad(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_deg2rad(lat1)) *
            math.cos(_deg2rad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return r * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  static double _deg2rad(double deg) => deg * math.pi / 180.0;

  // ── Persist to SharedPreferences ──────────────────────────────────────────

  Future<void> _persist(Position pos, String? place) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_kLat, pos.latitude);
    await prefs.setDouble(_kLng, pos.longitude);
    await prefs.setInt(_kTimestamp, DateTime.now().millisecondsSinceEpoch);
    if (place != null) {
      await prefs.setString(_kPlace, place);
    } else {
      await prefs.remove(_kPlace);
    }
  }
}
