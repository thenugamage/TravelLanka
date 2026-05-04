import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';
import 'auth_service.dart';

/// Immutable snapshot of a user's travel preferences.
class TravelPrefs {
  final String startLocation;
  final int days;
  final double budgetLkr;
  final int groupSize;
  final String pace;
  final String accommodation;
  final List<String> interests;
  final List<String> foodPrefs;
  final List<String> transportPrefs;
  final bool returnToStart;

  const TravelPrefs({
    this.startLocation = 'Colombo',
    this.days = 3,
    this.budgetLkr = 50000,
    this.groupSize = 1,
    this.pace = 'moderate',
    this.accommodation = 'mid-range',
    this.interests = const ['Cultural'],
    this.foodPrefs = const [],
    this.transportPrefs = const [],
    this.returnToStart = true,
  });

  factory TravelPrefs.fromMap(Map<String, dynamic> m) => TravelPrefs(
        startLocation: (m['start_location'] as String?) ?? 'Colombo',
        days: (m['days'] as int?) ?? 3,
        budgetLkr: (m['budget_lkr'] as num?)?.toDouble() ?? 50000,
        groupSize: (m['group_size'] as int?) ?? 1,
        pace: (m['pace'] as String?) ?? 'moderate',
        accommodation: (m['accommodation'] as String?) ?? 'mid-range',
        interests: _strList(m['interests']),
        foodPrefs: _strList(m['food_prefs']),
        transportPrefs: _strList(m['transport_prefs']),
        returnToStart: (m['return_to_start'] as bool?) ?? true,
      );

  Map<String, dynamic> toMap() => {
        'start_location': startLocation,
        'days': days,
        'budget_lkr': budgetLkr,
        'group_size': groupSize,
        'pace': pace,
        'accommodation': accommodation,
        'interests': interests,
        'food_prefs': foodPrefs,
        'transport_prefs': transportPrefs,
        'return_to_start': returnToStart,
      };

  TravelPrefs copyWith({
    String? startLocation,
    int? days,
    double? budgetLkr,
    int? groupSize,
    String? pace,
    String? accommodation,
    List<String>? interests,
    List<String>? foodPrefs,
    List<String>? transportPrefs,
    bool? returnToStart,
  }) =>
      TravelPrefs(
        startLocation: startLocation ?? this.startLocation,
        days: days ?? this.days,
        budgetLkr: budgetLkr ?? this.budgetLkr,
        groupSize: groupSize ?? this.groupSize,
        pace: pace ?? this.pace,
        accommodation: accommodation ?? this.accommodation,
        interests: interests ?? this.interests,
        foodPrefs: foodPrefs ?? this.foodPrefs,
        transportPrefs: transportPrefs ?? this.transportPrefs,
        returnToStart: returnToStart ?? this.returnToStart,
      );

  static List<String> _strList(dynamic v) {
    if (v == null) return [];
    if (v is List) return v.map((e) => e.toString()).toList();
    return [];
  }
}

/// Singleton that loads, caches, and syncs travel preferences.
///
/// Priority: backend (authenticated) > SharedPreferences cache > defaults.
class PreferencesService extends ChangeNotifier {
  PreferencesService._();
  static final PreferencesService instance = PreferencesService._();

  static const _cacheKey = 'travel_prefs_cache';

  TravelPrefs _prefs = const TravelPrefs();
  TravelPrefs get prefs => _prefs;

  /// Call once in main() after auth init.
  Future<void> init() async {
    await _loadFromCache();
    await _syncFromBackend();
  }

  Future<void> _loadFromCache() async {
    final sp = await SharedPreferences.getInstance();
    final raw = sp.getString(_cacheKey);
    if (raw != null) {
      try {
        _prefs = TravelPrefs.fromMap(jsonDecode(raw) as Map<String, dynamic>);
        notifyListeners();
      } catch (_) {}
    }
  }

  Future<void> _syncFromBackend() async {
    try {
      final token = await AuthService.getToken();
      if (token == null) return;
      final data = await ApiService.getPreferences(token: token);
      _prefs = TravelPrefs.fromMap(data);
      notifyListeners();
      await _writeCache(_prefs);
    } catch (_) {
      // Silently fall back to cached / default values.
    }
  }

  /// Persist new preferences both locally and to the backend (if logged in).
  Future<void> save(TravelPrefs updated) async {
    _prefs = updated;
    notifyListeners();
    await _writeCache(updated);
    try {
      final token = await AuthService.getToken();
      if (token != null) {
        await ApiService.updatePreferences(updated.toMap(), token: token);
      }
    } catch (_) {}
  }

  /// Called on logout — wipe the local cache so next user starts fresh.
  Future<void> clear() async {
    _prefs = const TravelPrefs();
    notifyListeners();
    final sp = await SharedPreferences.getInstance();
    await sp.remove(_cacheKey);
  }

  Future<void> _writeCache(TravelPrefs p) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setString(_cacheKey, jsonEncode(p.toMap()));
  }
}
