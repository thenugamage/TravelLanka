import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../services/api_service.dart';

// ══════════════════════════════════════════════════════════════════════════════
// Data models
// ══════════════════════════════════════════════════════════════════════════════

enum _PinKind { destination, hotel, attraction, restaurant }

class _Pin {
  final LatLng position;
  final _PinKind kind;
  final String name;
  final int day;
  final String? category;
  final double? rating;
  final double? priceOrFee;
  final String? photoUrl;
  final bool isFeeEntry;

  const _Pin({
    required this.position,
    required this.kind,
    required this.name,
    required this.day,
    this.category,
    this.rating,
    this.priceOrFee,
    this.photoUrl,
    this.isFeeEntry = false,
  });
}

/// One stop-to-stop travel leg with actual road data from the Directions API.
class _Leg {
  final String fromName;
  final String toName;
  final double distKm;
  final double durMin;
  final List<LatLng> roadPts; // decoded polyline for this leg
  const _Leg({
    required this.fromName,
    required this.toName,
    required this.distKm,
    required this.durMin,
    required this.roadPts,
  });
}

// ══════════════════════════════════════════════════════════════════════════════
// Screen
// ══════════════════════════════════════════════════════════════════════════════

class ItineraryMapScreen extends StatefulWidget {
  final Map<String, dynamic> itinerary;
  const ItineraryMapScreen({super.key, required this.itinerary});

  @override
  State<ItineraryMapScreen> createState() => _ItineraryMapScreenState();
}

class _ItineraryMapScreenState extends State<ItineraryMapScreen>
    with SingleTickerProviderStateMixin {
  // ── Map controller ──────────────────────────────────────────────────────────
  final Completer<GoogleMapController> _mapCompleter = Completer();
  GoogleMapController? _mapCtrl;

  // ── Parsed data ─────────────────────────────────────────────────────────────
  late final List<_Pin> _allPins;
  late final List<LatLng> _overviewPoints; // dest-to-dest for all-days route

  // ── Map overlays ────────────────────────────────────────────────────────────
  Set<Marker> _markers = {};
  Set<Polyline> _polylines = {};

  // ── UI state ────────────────────────────────────────────────────────────────
  int _selectedDay = 0;
  _Pin? _activePin;
  int _highlightedStop = -1;
  int _activeSegment = -1;
  bool _sidePanelOpen = true;
  double? _panelTop;

  // ── Route cache ─────────────────────────────────────────────────────────────
  // Key 0 = all-days overview polyline
  final Map<int, List<LatLng>> _routeCache = {};
  // Key = day, Value = ordered legs (each with road polyline + distance/time)
  final Map<int, List<_Leg>> _legs = {};
  bool _fetchingRoute = false;

  // ── Filters ─────────────────────────────────────────────────────────────────
  final Set<_PinKind> _visibleKinds = {
    _PinKind.hotel,
    _PinKind.attraction,
    _PinKind.restaurant,
  };

  // ── Marker bitmaps ──────────────────────────────────────────────────────────
  final Map<int, BitmapDescriptor> _dayIcons = {}; // day numbered circles
  final Map<String, BitmapDescriptor> _pinIcons =
      {}; // photo pins (stops + hotels)
  BitmapDescriptor _hotelFallback = BitmapDescriptor.defaultMarker;
  BitmapDescriptor _restFallback = BitmapDescriptor.defaultMarker;
  BitmapDescriptor? _arrowIcon;

  // ── Panel animation ─────────────────────────────────────────────────────────
  late final AnimationController _panelCtrl;
  late final Animation<Offset> _panelSlide;

  // ══════════════════════════════════════════════════════════════════════════
  // Colour palettes
  // ══════════════════════════════════════════════════════════════════════════

  static const _dayPalette = [
    Color(0xFF2176FF),
    Color(0xFF9B59B6),
    Color(0xFF27AE60),
    Color(0xFFE67E22),
    Color(0xFFE74C3C),
    Color(0xFF16A085),
  ];

  static const _catColors = <String, Color>{
    'beach': Color(0xFF2980B9),
    'nature': Color(0xFF27AE60),
    'temple': Color(0xFF8E44AD),
    'heritage': Color(0xFF795548),
    'wildlife': Color(0xFF2E7D32),
    'viewpoint': Color(0xFF0277BD),
    'culture': Color(0xFFAD1457),
    'adventure': Color(0xFFE65100),
    'spiritual': Color(0xFF6A1B9A),
    'history': Color(0xFF4E342E),
    'city': Color(0xFF37474F),
    'food': Color(0xFFBF360C),
    'waterfalls': Color(0xFF0097A7),
  };

  // Route colours
  static const _routeBlue = Color(0xFF1A73E8); // Google Maps blue
  static const _highlightOr = Color(0xFFFF6D00); // vivid orange highlight

  // ══════════════════════════════════════════════════════════════════════════
  // Lifecycle
  // ══════════════════════════════════════════════════════════════════════════

  @override
  void initState() {
    super.initState();
    _parsePins();
    _panelCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      value: 1,
    );
    _panelSlide = Tween<Offset>(
      begin: const Offset(1.3, 0),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _panelCtrl, curve: Curves.easeOutCubic));

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadIcons();
      _rebuildOverlays();
      _fetchOverviewRoute();
    });
  }

  @override
  void dispose() {
    _panelCtrl.dispose();
    _mapCtrl?.dispose();
    super.dispose();
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Data parsing
  // ══════════════════════════════════════════════════════════════════════════

  void _parsePins() {
    final days = widget.itinerary['days'] as List? ?? [];
    final pins = <_Pin>[];
    final route = <LatLng>[];

    for (final d in days) {
      final day = d as Map<String, dynamic>;
      final dayNum = day['day'] as int? ?? 0;
      final baseLat = (day['base_lat'] as num?)?.toDouble();
      final baseLng = (day['base_lng'] as num?)?.toDouble();
      final baseName = day['base'] as String? ?? 'Day $dayNum';

      if (baseLat != null && baseLng != null) {
        final pos = LatLng(baseLat, baseLng);
        if (route.isEmpty ||
            (route.last.latitude - baseLat).abs() > 0.001 ||
            (route.last.longitude - baseLng).abs() > 0.001) {
          route.add(pos);
        }
        pins.add(
          _Pin(
            position: pos,
            kind: _PinKind.destination,
            name: baseName,
            day: dayNum,
            photoUrl: day['photo_url'] as String?,
          ),
        );
      }

      // Hotel
      final hotel = day['hotel'] as Map<String, dynamic>?;
      if (hotel != null && baseLat != null && baseLng != null) {
        double? lat = (hotel['lat'] as num?)?.toDouble();
        double? lng = (hotel['lng'] as num?)?.toDouble();
        if (!_nearCoord(lat, lng, baseLat, baseLng, 50)) {
          lat = baseLat + 0.004;
          lng = baseLng + 0.004;
        }
        pins.add(
          _Pin(
            position: LatLng(lat!, lng!),
            kind: _PinKind.hotel,
            name: hotel['name'] as String? ?? 'Hotel',
            day: dayNum,
            rating: (hotel['rating'] as num?)?.toDouble(),
            priceOrFee: (hotel['price_per_night_lkr'] as num?)?.toDouble(),
            photoUrl: hotel['photo_url'] as String?,
          ),
        );
      }

      // Attractions (morning + afternoon)
      for (final slot in [
        day['morning'] as List? ?? [],
        day['afternoon'] as List? ?? [],
      ]) {
        for (final a in slot) {
          final attr = a as Map<String, dynamic>;
          final lat = (attr['lat'] as num?)?.toDouble();
          final lng = (attr['lng'] as num?)?.toDouble();
          if (lat != null && lng != null) {
            pins.add(
              _Pin(
                position: LatLng(lat, lng),
                kind: _PinKind.attraction,
                name: attr['name'] as String? ?? 'Attraction',
                day: dayNum,
                category: (attr['category'] as String?)?.toLowerCase(),
                rating: (attr['rating'] as num?)?.toDouble(),
                priceOrFee: (attr['entry_fee_lkr'] as num?)?.toDouble(),
                photoUrl: attr['photo_url'] as String?,
                isFeeEntry: true,
              ),
            );
          }
        }
      }

      // Restaurants
      for (final r in (day['restaurants'] as List? ?? [])) {
        final rest = r as Map<String, dynamic>;
        final lat = (rest['lat'] as num?)?.toDouble();
        final lng = (rest['lng'] as num?)?.toDouble();
        if (lat != null && lng != null) {
          pins.add(
            _Pin(
              position: LatLng(lat, lng),
              kind: _PinKind.restaurant,
              name: rest['name'] as String? ?? 'Restaurant',
              day: dayNum,
              category: 'food',
              rating: (rest['rating'] as num?)?.toDouble(),
              photoUrl: rest['photo_url'] as String?,
            ),
          );
        }
      }
    }

    _allPins = pins;
    _overviewPoints = route;
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Icon generation
  // ══════════════════════════════════════════════════════════════════════════

  Future<void> _loadIcons() async {
    _hotelFallback = BitmapDescriptor.defaultMarkerWithHue(
      BitmapDescriptor.hueBlue,
    );
    _restFallback = BitmapDescriptor.defaultMarkerWithHue(
      BitmapDescriptor.hueOrange,
    );

    // Day destination numbered circles
    for (int i = 1; i <= _numDays; i++) {
      final c = _dayPalette[(i - 1) % _dayPalette.length];
      try {
        _dayIcons[i] = await _makeNumberCircle('$i', c, 40);
      } catch (_) {
        _dayIcons[i] = BitmapDescriptor.defaultMarkerWithHue(
          BitmapDescriptor.hueViolet,
        );
      }
    }

    // Directional arrow
    try {
      _arrowIcon = await _makeArrow();
    } catch (_) {}

    // Pre-load hotel photo pins for all days
    for (final pin in _allPins.where((p) => p.kind == _PinKind.hotel)) {
      final key = 'h_${pin.day}';
      if (pin.photoUrl?.isNotEmpty == true) {
        try {
          _pinIcons[key] = await _makePhotoPin(
            url: pin.photoUrl!,
            accent: const Color(0xFF1565C0),
          );
        } catch (_) {}
      }
    }

    if (mounted) setState(() {});
  }

  /// Generates photo pins for attraction stops on [day].
  Future<void> _ensureStopPins(int day) async {
    final accent = _dayPalette[(day - 1) % _dayPalette.length];
    final attrs = _allPins
        .where((p) => p.day == day && p.kind == _PinKind.attraction)
        .toList();

    for (int i = 0; i < attrs.length; i++) {
      final pin = attrs[i];
      final key = 'a_${day}_$i';
      if (_pinIcons.containsKey(key)) continue;

      if (pin.photoUrl?.isNotEmpty == true) {
        try {
          _pinIcons[key] = await _makePhotoPin(
            url: pin.photoUrl!,
            accent: accent,
          );
          continue;
        } catch (_) {}
      }
      // Fallback: numbered circle
      try {
        _pinIcons[key] = await _makeNumberCircle('${i + 1}', accent, 34);
      } catch (_) {}
    }
  }

  // ── Photo circle pin ────────────────────────────────────────────────────────
  //
  //   ╭──────╮  34 px diameter circle
  //  │ photo │  filled with place photo, white border, accent ring
  //   ╰──┬───╯
  //      ▼      6 px accent-colour pointer

  Future<BitmapDescriptor> _makePhotoPin({
    required String url,
    required Color accent,
  }) async {
    final res = await http
        .get(Uri.parse(url))
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) throw Exception('${res.statusCode}');

    const double D = 34.0, ptr = 6.0, scale = 2.0;
    final double cW = D * scale, cH = (D + ptr) * scale;
    const double cx = D / 2, cy = D / 2;
    const double r = D / 2 - 2.0;

    final codec = await ui.instantiateImageCodec(
      res.bodyBytes,
      targetWidth: (D * scale).toInt(),
      targetHeight: (D * scale).toInt(),
    );
    final srcImg = (await codec.getNextFrame()).image;

    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec, ui.Rect.fromLTWH(0, 0, cW, cH));
    canvas.scale(scale, scale);

    // Drop shadow
    canvas.drawCircle(
      ui.Offset(cx, cy + 2),
      r,
      ui.Paint()
        ..color = const ui.Color(0x55000000)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 3),
    );

    // Clip and draw photo
    canvas.save();
    canvas.clipPath(
      ui.Path()
        ..addOval(ui.Rect.fromCircle(center: ui.Offset(cx, cy), radius: r)),
    );
    canvas.drawImageRect(
      srcImg,
      ui.Rect.fromLTWH(0, 0, srcImg.width.toDouble(), srcImg.height.toDouble()),
      ui.Rect.fromLTWH(cx - r, cy - r, r * 2, r * 2),
      ui.Paint(),
    );
    canvas.restore();

    // White border
    canvas.drawCircle(
      ui.Offset(cx, cy),
      r,
      ui.Paint()
        ..color = const ui.Color(0xFFFFFFFF)
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // Accent outer ring
    canvas.drawCircle(
      ui.Offset(cx, cy),
      r + 1.5,
      ui.Paint()
        ..color = ui.Color(accent.toARGB32())
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    // Downward pointer
    final tri = ui.Path()
      ..moveTo(cx - 5, D - 1.5)
      ..lineTo(cx + 5, D - 1.5)
      ..lineTo(cx, D + ptr - 1.5)
      ..close();
    canvas.drawPath(tri, ui.Paint()..color = ui.Color(accent.toARGB32()));
    canvas.drawPath(
      tri,
      ui.Paint()
        ..color = const ui.Color(0xFFFFFFFF)
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    srcImg.dispose();
    final img = await rec.endRecording().toImage(cW.toInt(), cH.toInt());
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return BitmapDescriptor.bytes(data!.buffer.asUint8List());
  }

  // ── Numbered circle ─────────────────────────────────────────────────────────

  Future<BitmapDescriptor> _makeNumberCircle(
    String label,
    Color fill,
    double sz,
  ) async {
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec, ui.Rect.fromLTWH(0, 0, sz, sz));
    final fs = sz * 0.38;

    canvas.drawCircle(
      ui.Offset(sz / 2, sz / 2 + 1.5),
      sz / 2 - 1,
      ui.Paint()
        ..color = const ui.Color(0x55000000)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 3),
    );
    canvas.drawCircle(
      ui.Offset(sz / 2, sz / 2),
      sz / 2 - 1.5,
      ui.Paint()..color = ui.Color(fill.toARGB32()),
    );
    canvas.drawCircle(
      ui.Offset(sz / 2, sz / 2),
      sz / 2 - 1.5,
      ui.Paint()
        ..color = const ui.Color(0xFFFFFFFF)
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = sz > 38 ? 2.5 : 2.0,
    );

    final pb =
        ui.ParagraphBuilder(
            ui.ParagraphStyle(textAlign: ui.TextAlign.center, fontSize: fs),
          )
          ..pushStyle(
            ui.TextStyle(
              color: const ui.Color(0xFFFFFFFF),
              fontSize: fs,
              fontWeight: ui.FontWeight.w800,
            ),
          )
          ..addText(label);
    final para = pb.build()..layout(ui.ParagraphConstraints(width: sz));
    canvas.drawParagraph(para, ui.Offset(0, (sz - para.height) / 2 - 0.5));

    final img = await rec.endRecording().toImage(sz.toInt(), sz.toInt());
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return BitmapDescriptor.bytes(data!.buffer.asUint8List());
  }

  // ── Directional arrow ───────────────────────────────────────────────────────
  //
  // A clean solid arrowhead (chevron-style) pointing NORTH (up).
  // Google Maps rotates the bitmap clockwise by `bearing` degrees where
  //   bearing = atan2(Δlng, Δlat) × 180/π
  // gives 0° = North, 90° = East, 180° = South — exactly matching Maps convention.
  // anchor (0.5, 1.0) places the arrow tip at the geographic position.

  Future<BitmapDescriptor> _makeArrow() async {
    const double W = 16.0, H = 20.0, scale = 2.0;
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec, ui.Rect.fromLTWH(0, 0, W * scale, H * scale));
    canvas.scale(scale, scale);

    // Solid filled arrowhead — tip at top-centre, base at bottom
    final path = ui.Path()
      ..moveTo(W * 0.50, 0.5) // tip
      ..lineTo(W * 0.85, H * 0.60) // right mid
      ..lineTo(W * 0.60, H * 0.52) // right notch
      ..lineTo(W * 0.60, H - 0.5) // right base
      ..lineTo(W * 0.40, H - 0.5) // left base
      ..lineTo(W * 0.40, H * 0.52) // left notch
      ..lineTo(W * 0.15, H * 0.60) // left mid
      ..close();

    // Route-blue fill with white outline so it pops on any map tile
    canvas.drawPath(path, ui.Paint()..color = const ui.Color(0xFF1A73E8));
    canvas.drawPath(
      path,
      ui.Paint()
        ..color = const ui.Color(0xFFFFFFFF)
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeJoin = ui.StrokeJoin.round,
    );

    final img = await rec.endRecording().toImage(
      (W * scale).toInt(),
      (H * scale).toInt(),
    );
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return BitmapDescriptor.bytes(data!.buffer.asUint8List());
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Route fetching — uses real Directions API per leg
  // ══════════════════════════════════════════════════════════════════════════

  /// Fetches the all-days overview route (destination → destination).
  Future<void> _fetchOverviewRoute() async {
    if (_routeCache.containsKey(0)) {
      _rebuildOverlays();
      return;
    }
    if (!mounted) return;
    setState(() => _fetchingRoute = true);

    try {
      final seen = <String>{};
      final uniq = <LatLng>[];
      for (final pt in _overviewPoints) {
        final k =
            '${pt.latitude.toStringAsFixed(4)}_${pt.longitude.toStringAsFixed(4)}';
        if (seen.add(k)) uniq.add(pt);
      }
      if (uniq.length >= 2) {
        final locs = uniq
            .asMap()
            .entries
            .map(
              (e) => {
                'lat': e.value.latitude,
                'lng': e.value.longitude,
                'name': 'D${e.key}',
              },
            )
            .toList();
        final result = await ApiService.getTripDistance(locs);
        final encoded = result['route_polyline'] as String?;
        if (encoded?.isNotEmpty == true && mounted) {
          _routeCache[0] = _decodePolyline(encoded!);
        }
      }
    } catch (_) {}

    if (mounted) {
      setState(() => _fetchingRoute = false);
      _rebuildOverlays();
    }
  }

  /// Fetches per-leg directions for day [day] using `getDirections` for each
  /// stop-to-stop pair. This gives accurate road polylines, distances and times
  /// for every leg — the correct production approach.
  Future<void> _fetchDayRoute(int day) async {
    if (_legs.containsKey(day)) {
      _rebuildOverlays();
      return;
    }
    if (!mounted) return;
    setState(() => _fetchingRoute = true);

    final dayPins = _allPins.where((p) => p.day == day).toList();
    final ordered = [
      ...dayPins.where((p) => p.kind == _PinKind.destination),
      ...dayPins.where((p) => p.kind == _PinKind.attraction),
      ...dayPins.where((p) => p.kind == _PinKind.hotel),
    ];

    if (ordered.length < 2) {
      if (mounted) setState(() => _fetchingRoute = false);
      return;
    }

    // Fetch each leg in parallel for speed
    final futures = <Future<_Leg?>>[];
    for (int k = 0; k < ordered.length - 1; k++) {
      final a = ordered[k];
      final b = ordered[k + 1];
      futures.add(_fetchOneLeg(a, b));
    }

    final results = await Future.wait(futures);

    // Build full-day merged polyline from legs
    final mergedPts = <LatLng>[];
    final legList = <_Leg>[];
    for (final leg in results) {
      if (leg != null) {
        if (mergedPts.isNotEmpty && leg.roadPts.isNotEmpty) {
          mergedPts.addAll(leg.roadPts.skip(1));
        } else {
          mergedPts.addAll(leg.roadPts);
        }
        legList.add(leg);
      }
    }

    if (mounted) {
      _routeCache[day] = mergedPts;
      _legs[day] = legList;
      setState(() => _fetchingRoute = false);
      _rebuildOverlays();
    }
  }

  /// Calls `getDirections` for a single origin→destination pair.
  /// Falls back to haversine estimate if the API fails.
  Future<_Leg?> _fetchOneLeg(_Pin from, _Pin to) async {
    try {
      final result = await ApiService.getDirections(
        originLat: from.position.latitude,
        originLng: from.position.longitude,
        destLat: to.position.latitude,
        destLng: to.position.longitude,
        mode: 'driving',
      );

      final encoded =
          result['polyline'] as String? ??
          result['route_polyline'] as String? ??
          result['overview_polyline'] as String?;
      final distM =
          (result['distance_m'] as num?)?.toDouble() ??
          (result['distance'] as num?)?.toDouble() ??
          0;
      final durS =
          (result['duration_s'] as num?)?.toDouble() ??
          (result['duration'] as num?)?.toDouble() ??
          0;

      final pts = (encoded?.isNotEmpty == true)
          ? _decodePolyline(encoded!)
          : [from.position, to.position]; // straight-line fallback

      // If API returned 0 distance, estimate from polyline length
      final distKm = distM > 0 ? distM / 1000 : _polylineLength(pts);
      final durMin = durS > 0
          ? durS / 60
          : (distKm / 60) * 60; // 60 km/h estimate

      return _Leg(
        fromName: from.name,
        toName: to.name,
        distKm: distKm,
        durMin: durMin,
        roadPts: pts,
      );
    } catch (_) {
      // Network failure — return haversine straight-line fallback
      final d = _haversine(
        from.position.latitude,
        from.position.longitude,
        to.position.latitude,
        to.position.longitude,
      );
      return _Leg(
        fromName: from.name,
        toName: to.name,
        distKm: d * 1.35,
        durMin: (d * 1.35) / 60 * 60,
        roadPts: [from.position, to.position],
      );
    }
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Overlay builder
  // ══════════════════════════════════════════════════════════════════════════

  void _rebuildOverlays() {
    final markers = <Marker>{};
    final polylines = <Polyline>{};

    if (_selectedDay == 0) {
      _buildAllDaysOverlay(markers, polylines);
    } else {
      _buildDayOverlay(markers, polylines);
    }

    // Segment highlight — drawn on top of everything
    _buildSegmentHighlight(polylines);

    setState(() {
      _markers = markers;
      _polylines = polylines;
    });
  }

  void _buildAllDaysOverlay(Set<Marker> markers, Set<Polyline> polylines) {
    final destPins =
        _allPins.where((p) => p.kind == _PinKind.destination).toList()
          ..sort((a, b) => a.day.compareTo(b.day));
    final positions = _jitter(destPins);

    for (final pin in destPins) {
      final pos = positions[pin.day] ?? pin.position;
      markers.add(
        Marker(
          markerId: MarkerId('dest_${pin.day}'),
          position: pos,
          icon:
              _dayIcons[pin.day] ??
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet),
          zIndexInt: _numDays - pin.day + 1,
          infoWindow: InfoWindow(title: 'Day ${pin.day}', snippet: pin.name),
          onTap: () {
            setState(() => _activePin = pin);
            _mapCtrl?.animateCamera(CameraUpdate.newLatLng(pos));
          },
        ),
      );
    }

    final road = _routeCache[0];
    if (road != null && road.isNotEmpty) {
      polylines.add(
        Polyline(
          polylineId: const PolylineId('overview'),
          points: road,
          color: _routeBlue,
          width: 5,
          jointType: JointType.round,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
        ),
      );
      _placeArrows(markers, road, 'ov', intervalKm: 30);
    } else if (_overviewPoints.length > 1) {
      polylines.add(
        Polyline(
          polylineId: const PolylineId('overview'),
          points: _overviewPoints,
          color: _routeBlue.withValues(alpha: 0.7),
          width: 4,
          patterns: [PatternItem.dash(20), PatternItem.gap(10)],
          jointType: JointType.round,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
        ),
      );
      _placeArrows(markers, _overviewPoints, 'ov', intervalKm: 30);
    }
  }

  void _buildDayOverlay(Set<Marker> markers, Set<Polyline> polylines) {
    final accent = _dayColor(_selectedDay);
    final dayPins = _allPins.where((p) => p.day == _selectedDay).toList();
    final destPin = dayPins.firstWhere(
      (p) => p.kind == _PinKind.destination,
      orElse: () => dayPins.first,
    );

    // Start destination marker
    markers.add(
      Marker(
        markerId: MarkerId('dest_${destPin.day}'),
        position: destPin.position,
        icon:
            _dayIcons[destPin.day] ??
            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet),
        zIndexInt: 5,
        infoWindow: InfoWindow(
          title: 'Day ${destPin.day} – Base',
          snippet: destPin.name,
        ),
        onTap: () {
          setState(() {
            _activePin = destPin;
            _highlightedStop = -1;
          });
          _mapCtrl?.animateCamera(CameraUpdate.newLatLng(destPin.position));
        },
      ),
    );

    // Hotel markers
    if (_visibleKinds.contains(_PinKind.hotel)) {
      for (final pin in dayPins.where((p) => p.kind == _PinKind.hotel)) {
        final icon = _pinIcons['h_${pin.day}'] ?? _hotelFallback;
        markers.add(
          Marker(
            markerId: MarkerId('hotel_${pin.day}'),
            position: pin.position,
            icon: icon,
            zIndexInt: 2,
            infoWindow: InfoWindow(title: 'Hotel', snippet: pin.name),
            onTap: () {
              setState(() {
                _activePin = pin;
                _highlightedStop = -1;
              });
              _mapCtrl?.animateCamera(CameraUpdate.newLatLng(pin.position));
            },
          ),
        );
      }
    }

    // Attraction markers with photo pins
    if (_visibleKinds.contains(_PinKind.attraction)) {
      final attrs = dayPins
          .where((p) => p.kind == _PinKind.attraction)
          .toList();
      for (int i = 0; i < attrs.length; i++) {
        final pin = attrs[i];
        final icon =
            _pinIcons['a_${_selectedDay}_$i'] ??
            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen);
        final cat = pin.category != null
            ? '${pin.category![0].toUpperCase()}${pin.category!.substring(1)}'
            : 'Attraction';
        markers.add(
          Marker(
            markerId: MarkerId('attr_${pin.day}_$i'),
            position: pin.position,
            icon: icon,
            zIndexInt: 3,
            infoWindow: InfoWindow(
              title: 'Stop ${i + 1}/${attrs.length} – $cat',
              snippet: pin.name,
            ),
            onTap: () {
              setState(() {
                _activePin = pin;
                _highlightedStop = i;
              });
              _mapCtrl?.animateCamera(CameraUpdate.newLatLng(pin.position));
            },
          ),
        );
      }
    }

    // Restaurant markers
    if (_visibleKinds.contains(_PinKind.restaurant)) {
      for (final pin in dayPins.where((p) => p.kind == _PinKind.restaurant)) {
        markers.add(
          Marker(
            markerId: MarkerId('rest_${pin.day}_${pin.name}'),
            position: pin.position,
            icon: _restFallback,
            zIndexInt: 2,
            infoWindow: InfoWindow(title: 'Restaurant', snippet: pin.name),
            onTap: () {
              setState(() {
                _activePin = pin;
                _highlightedStop = -1;
              });
              _mapCtrl?.animateCamera(CameraUpdate.newLatLng(pin.position));
            },
          ),
        );
      }
    }

    // Route polyline
    final road = _routeCache[_selectedDay];
    if (road != null && road.isNotEmpty) {
      polylines.add(
        Polyline(
          polylineId: const PolylineId('day_route'),
          points: road,
          color: accent,
          width: 5,
          jointType: JointType.round,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
        ),
      );
      _placeArrows(markers, road, 'd$_selectedDay', intervalKm: 10);
    } else {
      // Show dashed straight-line fallback while route loads
      final flow = [
        destPin,
        ...dayPins.where((p) => p.kind == _PinKind.attraction),
        ...dayPins.where((p) => p.kind == _PinKind.hotel),
      ];
      if (flow.length > 1) {
        final pts = flow.map((p) => p.position).toList();
        polylines.add(
          Polyline(
            polylineId: const PolylineId('day_route'),
            points: pts,
            color: accent.withValues(alpha: 0.5),
            width: 3,
            patterns: [PatternItem.dash(12), PatternItem.gap(6)],
            jointType: JointType.round,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
          ),
        );
        _placeArrows(markers, pts, 'd$_selectedDay', intervalKm: 10);
      }
    }
  }

  /// Draws the highlighted leg (orange) when a segment chip is tapped.
  /// Uses the actual road polyline for that leg from `_legs[day][segIdx].roadPts`.
  void _buildSegmentHighlight(Set<Polyline> polylines) {
    if (_selectedDay == 0 || _activeSegment < 0) return;
    final legList = _legs[_selectedDay];
    if (legList == null || _activeSegment >= legList.length) return;
    final leg = legList[_activeSegment];
    if (leg.roadPts.length < 2) return;

    polylines.add(
      Polyline(
        polylineId: const PolylineId('seg_highlight'),
        points: leg.roadPts,
        color: _highlightOr,
        width: 7,
        zIndex: 20,
        jointType: JointType.round,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Arrow placement — distance-based subsampling
  // ══════════════════════════════════════════════════════════════════════════

  /// Places one directional arrow every [intervalKm] km along [pts].
  /// bearing = atan2(Δlng, Δlat) gives clockwise-from-North degrees,
  /// matching Google Maps Marker.rotation convention exactly.
  void _placeArrows(
    Set<Marker> markers,
    List<LatLng> pts,
    String prefix, {
    double intervalKm = 10,
  }) {
    if (_arrowIcon == null || pts.length < 2) return;
    double accumulated = 0;
    int idx = 0;

    for (int i = 0; i < pts.length - 1; i++) {
      final a = pts[i];
      final b = pts[i + 1];
      final seg = _haversine(a.latitude, a.longitude, b.latitude, b.longitude);
      double walked = 0;

      while (walked < seg) {
        final need = intervalKm - accumulated;
        if (walked + need > seg) {
          accumulated += seg - walked;
          break;
        }
        walked += need;
        accumulated = 0;

        final t = walked / seg;
        final dLat = b.latitude - a.latitude;
        final dLng = b.longitude - a.longitude;
        // atan2(Δlng, Δlat): 0=North, 90=East, 180=South — correct for Maps rotation
        final bearing = atan2(dLng, dLat) * 180 / pi;

        markers.add(
          Marker(
            markerId: MarkerId('${prefix}_arr_${idx++}'),
            position: LatLng(a.latitude + dLat * t, a.longitude + dLng * t),
            icon: _arrowIcon!,
            rotation: bearing,
            anchor: const Offset(0.5, 1.0), // tip at top of bitmap
            flat: true,
            zIndexInt: 8,
            consumeTapEvents: false,
          ),
        );
      }
    }
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Camera helpers
  // ══════════════════════════════════════════════════════════════════════════

  Future<void> _fitBounds() async {
    final ctrl = _mapCtrl;
    if (ctrl == null) return;

    if (_selectedDay != 0) {
      final dest = _allPins.firstWhere(
        (p) => p.day == _selectedDay && p.kind == _PinKind.destination,
        orElse: () => _allPins.first,
      );
      await ctrl.animateCamera(CameraUpdate.newLatLngZoom(dest.position, 13));
      return;
    }

    final dests = _allPins
        .where((p) => p.kind == _PinKind.destination)
        .toList();
    if (dests.isEmpty) return;
    if (dests.length == 1) {
      await ctrl.animateCamera(
        CameraUpdate.newLatLngZoom(dests.first.position, 12),
      );
      return;
    }

    double minLat = dests.first.position.latitude, maxLat = minLat;
    double minLng = dests.first.position.longitude, maxLng = minLng;
    for (final p in dests) {
      if (p.position.latitude < minLat) minLat = p.position.latitude;
      if (p.position.latitude > maxLat) maxLat = p.position.latitude;
      if (p.position.longitude < minLng) minLng = p.position.longitude;
      if (p.position.longitude > maxLng) maxLng = p.position.longitude;
    }
    await ctrl.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(minLat - 0.04, minLng - 0.03),
          northeast: LatLng(maxLat + 0.04, maxLng + 0.03),
        ),
        56,
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Geo utilities
  // ══════════════════════════════════════════════════════════════════════════

  static double _haversine(double lat1, double lng1, double lat2, double lng2) {
    const R = 6371.0;
    final dLat = (lat2 - lat1) * pi / 180;
    final dLng = (lng2 - lng1) * pi / 180;
    final a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180) *
            cos(lat2 * pi / 180) *
            sin(dLng / 2) *
            sin(dLng / 2);
    return R * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  static double _polylineLength(List<LatLng> pts) {
    double d = 0;
    for (int i = 0; i < pts.length - 1; i++) {
      d += _haversine(
        pts[i].latitude,
        pts[i].longitude,
        pts[i + 1].latitude,
        pts[i + 1].longitude,
      );
    }
    return d;
  }

  bool _nearCoord(
    double? lat,
    double? lng,
    double rLat,
    double rLng,
    double maxKm,
  ) {
    if (lat == null || lng == null) return false;
    return _haversine(lat, lng, rLat, rLng) <= maxKm;
  }

  static List<LatLng> _decodePolyline(String enc) {
    final res = <LatLng>[];
    int i = 0, lat = 0, lng = 0;
    while (i < enc.length) {
      int shift = 0, b = 0, val = 0;
      do {
        b = enc.codeUnitAt(i++) - 63;
        val |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      lat += (val & 1) != 0 ? ~(val >> 1) : (val >> 1);
      shift = 0;
      val = 0;
      do {
        b = enc.codeUnitAt(i++) - 63;
        val |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      lng += (val & 1) != 0 ? ~(val >> 1) : (val >> 1);
      res.add(LatLng(lat / 1e5, lng / 1e5));
    }
    return res;
  }

  Map<int, LatLng> _jitter(List<_Pin> pins) {
    const off = 0.012;
    final pos = <int, LatLng>{for (final p in pins) p.day: p.position};
    final days = pos.keys.toList()..sort();
    for (int i = 0; i < days.length; i++) {
      for (int j = i + 1; j < days.length; j++) {
        final a = pos[days[i]]!;
        final b = pos[days[j]]!;
        if ((a.latitude - b.latitude).abs() < off &&
            (a.longitude - b.longitude).abs() < off) {
          pos[days[i]] = LatLng(a.latitude + off, a.longitude);
        }
      }
    }
    return pos;
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Getters / helpers
  // ══════════════════════════════════════════════════════════════════════════

  int get _numDays => (widget.itinerary['days'] as List? ?? []).length;
  Color _dayColor(int d) => _dayPalette[(d - 1) % _dayPalette.length];
  Color _stopColor(_Pin p) =>
      _catColors[p.category ?? ''] ?? _dayColor(_selectedDay);
  String get _title => _selectedDay == 0
      ? '$_numDays-Day Trip Map'
      : 'Day $_selectedDay  •  ${_allPins.firstWhere((p) => p.kind == _PinKind.destination && p.day == _selectedDay, orElse: () => _allPins.first).name}';

  List<_Pin> get _dayAttractions => _allPins
      .where((p) => p.day == _selectedDay && p.kind == _PinKind.attraction)
      .toList();

  void _flyToStop(_Pin pin, int idx) {
    setState(() {
      _activePin = pin;
      _highlightedStop = idx;
    });
    _mapCtrl?.animateCamera(CameraUpdate.newLatLngZoom(pin.position, 15));
  }

  void _togglePanel() {
    setState(() => _sidePanelOpen = !_sidePanelOpen);
    _sidePanelOpen ? _panelCtrl.forward() : _panelCtrl.reverse();
  }

  String _fmtDist(double km) =>
      km >= 1 ? '${km.toStringAsFixed(1)} km' : '${(km * 1000).round()} m';

  String _fmtDur(double min) =>
      min >= 60 ? '${(min / 60).toStringAsFixed(1)} h' : '${min.round()} min';

  String _trunc(String s, int n) => s.length <= n ? s : '${s.substring(0, n)}…';

  String _fmt(double v) => v
      .toStringAsFixed(0)
      .replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (m) => '${m[1]},',
      );

  // ══════════════════════════════════════════════════════════════════════════
  // Build
  // ══════════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    final attrs = _dayAttractions;
    final showPanel = _selectedDay != 0 && attrs.isNotEmpty;

    return Scaffold(
      body: Stack(
        children: [
          _buildMap(),

          // Top UI: back button + day filter + category chips
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _topBar(),
                const SizedBox(height: 8),
                _dayFilterRow(),
                if (_selectedDay != 0) ...[
                  const SizedBox(height: 6),
                  _categoryChips(),
                ],
              ],
            ),
          ),

          // Overlays
          if (_fetchingRoute) _loadingBanner(),
          if (_selectedDay == 0 && !_fetchingRoute) _overviewBanner(),
          if (_selectedDay != 0 && !_fetchingRoute) _legend(),
          _zoomControls(),
          if (_selectedDay != 0) _segmentStrip(),
          if (showPanel) ..._sidePanel(attrs),
          if (_activePin != null) _pinSheet(_activePin!),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Map widget
  // ══════════════════════════════════════════════════════════════════════════

  Widget _buildMap() => GoogleMap(
    initialCameraPosition: const CameraPosition(
      target: LatLng(7.8731, 80.7718),
      zoom: 8,
    ),
    mapType: MapType.normal,
    markers: _markers,
    polylines: _polylines,
    myLocationEnabled: false,
    myLocationButtonEnabled: false,
    zoomControlsEnabled: false,
    compassEnabled: true,
    mapToolbarEnabled: false,
    onMapCreated: (ctrl) {
      _mapCtrl = ctrl;
      if (!_mapCompleter.isCompleted) _mapCompleter.complete(ctrl);
      Future.delayed(const Duration(milliseconds: 350), _fitBounds);
    },
    onTap: (_) => setState(() {
      _activePin = null;
      _activeSegment = -1;
      _rebuildOverlays();
    }),
  );

  // ══════════════════════════════════════════════════════════════════════════
  // Top bar
  // ══════════════════════════════════════════════════════════════════════════

  Widget _topBar() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
    child: Row(
      children: [
        _pill(
          onTap: () => Navigator.pop(context),
          child: const Icon(
            Icons.arrow_back_ios_new,
            color: Color(0xFF33A1FD),
            size: 16,
          ),
          w: 44,
          h: 44,
          round: true,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _pill(
            child: Row(
              children: [
                const Icon(
                  Icons.map_outlined,
                  color: Color(0xFF33A1FD),
                  size: 16,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                GestureDetector(
                  onTap: _fitBounds,
                  child: const Icon(
                    Icons.center_focus_strong,
                    color: Color(0xFF33A1FD),
                    size: 20,
                  ),
                ),
              ],
            ),
            px: 14,
            py: 11,
          ),
        ),
      ],
    ),
  );

  // ══════════════════════════════════════════════════════════════════════════
  // Day filter chips
  // ══════════════════════════════════════════════════════════════════════════

  Widget _dayFilterRow() => SizedBox(
    height: 38,
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      itemCount: _numDays + 1,
      itemBuilder: (_, i) {
        final sel = _selectedDay == i;
        final label = i == 0 ? 'All Days' : 'Day $i';
        final accent = i == 0 ? _routeBlue : _dayColor(i);
        return GestureDetector(
          onTap: () {
            if (_selectedDay == i) return;
            setState(() {
              _selectedDay = i;
              _activePin = null;
              _highlightedStop = -1;
              _activeSegment = -1;
              if (i != 0) {
                _sidePanelOpen = true;
                _panelCtrl.value = 1;
                _panelTop = null;
              }
            });
            _rebuildOverlays();
            Future.delayed(const Duration(milliseconds: 60), _fitBounds);
            if (i != 0) {
              _ensureStopPins(i).then((_) {
                if (mounted) _rebuildOverlays();
              });
              _fetchDayRoute(i);
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.only(right: 8),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: sel
                  ? accent
                  : const Color(0xFF0E1320).withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: sel ? Colors.transparent : accent.withValues(alpha: 0.5),
                width: 1.3,
              ),
              boxShadow: sel
                  ? [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.4),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Text(
              label,
              style: TextStyle(
                color: sel ? Colors.white : const Color(0xFFCCCCCC),
                fontSize: 12,
                fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        );
      },
    ),
  );

  // ══════════════════════════════════════════════════════════════════════════
  // Category filter chips
  // ══════════════════════════════════════════════════════════════════════════

  Widget _categoryChips() => SizedBox(
    height: 34,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      children: [
        _chip('All', _visibleKinds.length == 3, const Color(0xFF455A64), () {
          setState(() {
            _visibleKinds
              ..add(_PinKind.hotel)
              ..add(_PinKind.attraction)
              ..add(_PinKind.restaurant);
          });
          _rebuildOverlays();
        }),
        const SizedBox(width: 6),
        _chip(
          'Hotels',
          _visibleKinds.contains(_PinKind.hotel),
          const Color(0xFF1565C0),
          () {
            setState(
              () => _visibleKinds.contains(_PinKind.hotel)
                  ? _visibleKinds.remove(_PinKind.hotel)
                  : _visibleKinds.add(_PinKind.hotel),
            );
            _rebuildOverlays();
          },
        ),
        const SizedBox(width: 6),
        _chip(
          'Attractions',
          _visibleKinds.contains(_PinKind.attraction),
          const Color(0xFF2E7D32),
          () {
            setState(
              () => _visibleKinds.contains(_PinKind.attraction)
                  ? _visibleKinds.remove(_PinKind.attraction)
                  : _visibleKinds.add(_PinKind.attraction),
            );
            _rebuildOverlays();
          },
        ),
        const SizedBox(width: 6),
        _chip(
          'Restaurants',
          _visibleKinds.contains(_PinKind.restaurant),
          const Color(0xFFBF360C),
          () {
            setState(
              () => _visibleKinds.contains(_PinKind.restaurant)
                  ? _visibleKinds.remove(_PinKind.restaurant)
                  : _visibleKinds.add(_PinKind.restaurant),
            );
            _rebuildOverlays();
          },
        ),
      ],
    ),
  );

  Widget _chip(String label, bool active, Color color, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: active ? color : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: active ? color : const Color(0xFFBBBBBB),
              width: 1.4,
            ),
            boxShadow: [
              BoxShadow(
                color: active
                    ? color.withValues(alpha: 0.3)
                    : Colors.black.withValues(alpha: 0.08),
                blurRadius: active ? 8 : 3,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            label,
            style: TextStyle(
              color: active ? Colors.white : const Color(0xFF333333),
              fontSize: 11,
              fontWeight: active ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ),
      );

  // ══════════════════════════════════════════════════════════════════════════
  // Side panel (draggable stop list)
  // ══════════════════════════════════════════════════════════════════════════

  List<Widget> _sidePanel(List<_Pin> attrs) {
    final accent = _dayColor(_selectedDay);
    final screenH = MediaQuery.of(context).size.height;
    final safeTop = MediaQuery.of(context).padding.top;

    const double rowH = 52, headH = 42, footH = 28, buf = 6;
    final double panelH = (headH + attrs.length * rowH + footH + buf).clamp(
      0.0,
      screenH * 0.58,
    );

    final double defTop = safeTop + 112;
    final double minTop = safeTop + 58;
    final double maxTop = screenH - panelH - 28;
    final double top = (_panelTop ?? defTop).clamp(minTop, maxTop);
    final double btnTop = top + panelH / 2 - 24;

    void drag(DragUpdateDetails d) =>
        setState(() => _panelTop = (top + d.delta.dy).clamp(minTop, maxTop));

    final toggle = Positioned(
      right: _sidePanelOpen ? 160 : 0,
      top: btnTop,
      child: GestureDetector(
        onTap: _togglePanel,
        onVerticalDragUpdate: drag,
        child: Container(
          width: 22,
          height: 48,
          decoration: BoxDecoration(
            color: const Color(0xFF0E1320).withValues(alpha: 0.94),
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(10),
            ),
            border: Border.all(color: accent.withValues(alpha: 0.5)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 8,
              ),
            ],
          ),
          child: Icon(
            _sidePanelOpen ? Icons.chevron_right : Icons.chevron_left,
            color: accent,
            size: 16,
          ),
        ),
      ),
    );

    final panel = Positioned(
      right: 0,
      top: top,
      child: SlideTransition(
        position: _panelSlide,
        child: GestureDetector(
          onVerticalDragUpdate: drag,
          child: SizedBox(
            height: panelH,
            child: Container(
              width: 160,
              decoration: BoxDecoration(
                color: const Color(0xFF0D1117).withValues(alpha: 0.97),
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(18),
                ),
                border: Border.all(color: accent.withValues(alpha: 0.35)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.5),
                    blurRadius: 18,
                    offset: const Offset(-4, 0),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: accent.withValues(alpha: 0.2),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Day $_selectedDay Stops',
                            style: TextStyle(
                              color: accent,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.drag_indicator_rounded,
                          color: accent.withValues(alpha: 0.55),
                          size: 14,
                        ),
                      ],
                    ),
                  ),
                  // Stops
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      itemCount: attrs.length,
                      itemBuilder: (_, i) {
                        final pin = attrs[i];
                        final hl = _highlightedStop == i;
                        final sc = _stopColor(pin);
                        return GestureDetector(
                          onTap: () => _flyToStop(pin, i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            margin: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: hl
                                  ? accent.withValues(alpha: 0.18)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: hl
                                    ? accent.withValues(alpha: 0.55)
                                    : Colors.transparent,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: sc.withValues(alpha: 0.18),
                                    border: Border.all(
                                      color: sc.withValues(alpha: 0.7),
                                      width: 1.4,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '${i + 1}',
                                      style: TextStyle(
                                        color: sc,
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        pin.name,
                                        style: TextStyle(
                                          color: hl
                                              ? Colors.white
                                              : const Color(0xFFCCCCCC),
                                          fontSize: 11,
                                          fontWeight: hl
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          height: 1.3,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      if (pin.category != null) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          '${pin.category![0].toUpperCase()}${pin.category!.substring(1)}',
                                          style: TextStyle(
                                            color: sc.withValues(alpha: 0.8),
                                            fontSize: 9,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                      if (pin.rating != null) ...[
                                        const SizedBox(height: 2),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.star_rounded,
                                              color: Color(0xFFFFD700),
                                              size: 10,
                                            ),
                                            const SizedBox(width: 2),
                                            Text(
                                              pin.rating!.toStringAsFixed(1),
                                              style: const TextStyle(
                                                color: Color(0xFFFFD700),
                                                fontSize: 9,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.my_location_rounded,
                                  color: hl ? accent : const Color(0xFF3D4455),
                                  size: 12,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  // Footer
                  Container(
                    padding: const EdgeInsets.fromLTRB(10, 5, 10, 7),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(color: accent.withValues(alpha: 0.15)),
                      ),
                    ),
                    child: const Center(
                      child: Text(
                        'Tap • Drag to move',
                        style: TextStyle(color: Color(0xFF556677), fontSize: 9),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return [panel, toggle];
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Segment distance / time strip
  // ══════════════════════════════════════════════════════════════════════════

  Widget _segmentStrip() {
    final legList = _legs[_selectedDay];
    if (legList == null || legList.isEmpty) return const SizedBox.shrink();
    final accent = _dayColor(_selectedDay);

    final dayPins = _allPins.where((p) => p.day == _selectedDay).toList();
    final ordered = [
      dayPins.firstWhere(
        (p) => p.kind == _PinKind.destination,
        orElse: () => dayPins.first,
      ),
      ...dayPins.where((p) => p.kind == _PinKind.attraction),
      if (dayPins.any((p) => p.kind == _PinKind.hotel))
        dayPins.firstWhere((p) => p.kind == _PinKind.hotel),
    ];

    return Positioned(
      left: 0,
      right: 0,
      bottom: 88,
      child: SizedBox(
        height: 62,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          itemCount: legList.length,
          itemBuilder: (_, i) {
            final leg = legList[i];
            final isActive = _activeSegment == i;
            return GestureDetector(
              onTap: () {
                setState(() => _activeSegment = isActive ? -1 : i);
                _rebuildOverlays();
                if (!isActive && i + 1 < ordered.length) {
                  final a = ordered[i].position;
                  final b = ordered[i + 1].position;
                  _mapCtrl?.animateCamera(
                    CameraUpdate.newLatLngZoom(
                      LatLng(
                        (a.latitude + b.latitude) / 2,
                        (a.longitude + b.longitude) / 2,
                      ),
                      14,
                    ),
                  );
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isActive
                      ? accent
                      : Colors.white.withValues(alpha: 0.97),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isActive ? accent : accent.withValues(alpha: 0.40),
                    width: 1.3,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.15),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Stop names
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.trip_origin,
                          size: 9,
                          color: isActive
                              ? Colors.white70
                              : accent.withValues(alpha: 0.7),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          _trunc(leg.fromName, 9),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w500,
                            color: isActive
                                ? Colors.white70
                                : const Color(0xFF444444),
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward,
                          size: 9,
                          color: isActive
                              ? Colors.white38
                              : const Color(0xFFAAAAAA),
                        ),
                        Text(
                          _trunc(leg.toName, 9),
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w500,
                            color: isActive
                                ? Colors.white70
                                : const Color(0xFF444444),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    // Distance + time — real values from Directions API
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.straighten,
                          size: 12,
                          color: isActive ? Colors.white : accent,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          _fmtDist(leg.distKm),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isActive ? Colors.white : accent,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Icon(
                          Icons.directions_car,
                          size: 12,
                          color: isActive
                              ? Colors.white70
                              : const Color(0xFF777777),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          _fmtDur(leg.durMin),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isActive
                                ? Colors.white70
                                : const Color(0xFF555555),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Secondary UI widgets
  // ══════════════════════════════════════════════════════════════════════════

  Widget _loadingBanner() => Positioned(
    bottom: 24,
    left: 0,
    right: 0,
    child: Center(
      child: _pill(
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 13,
              height: 13,
              child: CircularProgressIndicator(
                strokeWidth: 1.8,
                color: Color(0xFF33A1FD),
              ),
            ),
            SizedBox(width: 8),
            Text(
              'Loading route…',
              style: TextStyle(
                color: Color(0xFF33A1FD),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        px: 14,
        py: 9,
      ),
    ),
  );

  Widget _overviewBanner() => Positioned(
    bottom: 24,
    left: 14,
    right: 14,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1117).withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _routeBlue.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: _routeBlue.withValues(alpha: 0.15),
              shape: BoxShape.circle,
              border: Border.all(color: _routeBlue.withValues(alpha: 0.4)),
            ),
            child: const Icon(
              Icons.route_outlined,
              color: Color(0xFF33A1FD),
              size: 16,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Trip Overview',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Tap Day 1 – Day $_numDays for route details & distances.',
                  style: const TextStyle(
                    color: Color(0xFF8899AA),
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _legend() {
    final dayPins = _allPins.where((p) => p.day == _selectedDay).toList();
    final hasH =
        dayPins.any((p) => p.kind == _PinKind.hotel) &&
        _visibleKinds.contains(_PinKind.hotel);
    final hasA =
        dayPins.any((p) => p.kind == _PinKind.attraction) &&
        _visibleKinds.contains(_PinKind.attraction);
    final hasR =
        dayPins.any((p) => p.kind == _PinKind.restaurant) &&
        _visibleKinds.contains(_PinKind.restaurant);
    final ac = _dayColor(_selectedDay);
    return Positioned(
      bottom: 158,
      left: 14,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
        decoration: BoxDecoration(
          color: const Color(0xFF0D1117).withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _lr(ac, Icons.location_on, 'Day $_selectedDay Base'),
            if (hasA) ...[
              const SizedBox(height: 5),
              _lr(ac, Icons.photo_camera_outlined, 'Photo pins'),
            ],
            if (hasH) ...[
              const SizedBox(height: 5),
              _lr(const Color(0xFF1565C0), Icons.hotel_outlined, 'Hotel'),
            ],
            if (hasR) ...[
              const SizedBox(height: 5),
              _lr(
                const Color(0xFFBF360C),
                Icons.restaurant_outlined,
                'Restaurant',
              ),
            ],
            if (_activeSegment >= 0) ...[
              const SizedBox(height: 5),
              _lr(_highlightOr, Icons.route, 'Selected leg'),
            ],
            const SizedBox(height: 6),
            const Text(
              'Tap pin for details',
              style: TextStyle(color: Color(0xFF556677), fontSize: 9),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lr(Color c, IconData icon, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: c, size: 13),
      const SizedBox(width: 6),
      Text(
        label,
        style: const TextStyle(
          color: Color(0xFFCCCCCC),
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );

  Widget _zoomControls() => Positioned(
    right: 14,
    bottom: 158,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _zBtn(Icons.add, () => _mapCtrl?.animateCamera(CameraUpdate.zoomIn())),
        const SizedBox(height: 6),
        _zBtn(
          Icons.remove,
          () => _mapCtrl?.animateCamera(CameraUpdate.zoomOut()),
        ),
      ],
    ),
  );

  Widget _zBtn(IconData icon, VoidCallback onTap) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF0D1117).withValues(alpha: 0.90),
        border: Border.all(color: _routeBlue.withValues(alpha: 0.4)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 8),
        ],
      ),
      child: Icon(icon, color: const Color(0xFF33A1FD), size: 20),
    ),
  );

  // ══════════════════════════════════════════════════════════════════════════
  // Pin detail sheet
  // ══════════════════════════════════════════════════════════════════════════

  Widget _pinSheet(_Pin pin) {
    final ac = switch (pin.kind) {
      _PinKind.destination =>
        _selectedDay > 0 ? _dayColor(pin.day) : _routeBlue,
      _PinKind.hotel => const Color(0xFF1565C0),
      _PinKind.attraction =>
        _catColors[pin.category ?? ''] ?? const Color(0xFF27AE60),
      _PinKind.restaurant => const Color(0xFFBF360C),
    };

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: GestureDetector(
        onVerticalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) > 200) setState(() => _activePin = null);
        },
        child: Container(
          margin: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF0D1117),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: ac.withValues(alpha: 0.5)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 24,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 10),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF3D4455),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              if (pin.photoUrl?.isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.network(
                      pin.photoUrl!,
                      height: 150,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _badge(pin, ac),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            pin.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => setState(() => _activePin = null),
                          child: const Icon(
                            Icons.close,
                            color: Color(0xFF556677),
                            size: 18,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      children: [
                        _meta(
                          Icons.calendar_today_outlined,
                          'Day ${pin.day}',
                          const Color(0xFF8899AA),
                        ),
                        if (pin.rating != null)
                          _meta(
                            Icons.star_rounded,
                            pin.rating!.toStringAsFixed(1),
                            const Color(0xFFFFD700),
                          ),
                        if ((pin.priceOrFee ?? 0) > 0)
                          _meta(
                            pin.isFeeEntry
                                ? Icons.local_activity_outlined
                                : Icons.hotel_outlined,
                            pin.isFeeEntry
                                ? 'Entry: LKR ${_fmt(pin.priceOrFee!)}'
                                : 'LKR ${_fmt(pin.priceOrFee!)}/night',
                            const Color(0xFF27AE60),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    GestureDetector(
                      onTap: () async {
                        final uri = Uri.parse(
                          'https://www.google.com/maps/search/?api=1'
                          '&query=${pin.position.latitude},${pin.position.longitude}',
                        );
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        }
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        decoration: BoxDecoration(
                          color: ac.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: ac.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.map_outlined, color: ac, size: 15),
                            const SizedBox(width: 7),
                            Text(
                              'Open in Google Maps',
                              style: TextStyle(
                                color: ac,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _badge(_Pin pin, Color c) {
    final (label, icon) = switch (pin.kind) {
      _PinKind.destination => ('Destination', Icons.location_on_outlined),
      _PinKind.hotel => ('Hotel', Icons.hotel_outlined),
      _PinKind.attraction => (
        () {
          final cat = pin.category ?? 'Attraction';
          return cat[0].toUpperCase() + cat.substring(1);
        }(),
        Icons.attractions_outlined,
      ),
      _PinKind.restaurant => ('Restaurant', Icons.restaurant_outlined),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: c, size: 12),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: c,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _meta(IconData icon, String label, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, color: color, size: 13),
      const SizedBox(width: 4),
      Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    ],
  );

  // Shared pill container (top bar elements)
  Widget _pill({
    required Widget child,
    VoidCallback? onTap,
    double px = 0,
    double py = 0,
    bool round = false,
    double? w,
    double? h,
  }) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: w,
      height: h,
      padding: EdgeInsets.symmetric(horizontal: px, vertical: py),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1117).withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(round ? 50 : 14),
        border: Border.all(color: _routeBlue.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 8),
        ],
      ),
      child: child,
    ),
  );
}
