import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_service.dart';

// ── Data model ────────────────────────────────────────────────────────────────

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

// ── Screen ────────────────────────────────────────────────────────────────────

class ItineraryMapScreen extends StatefulWidget {
  final Map<String, dynamic> itinerary;
  const ItineraryMapScreen({super.key, required this.itinerary});

  @override
  State<ItineraryMapScreen> createState() => _ItineraryMapScreenState();
}

class _ItineraryMapScreenState extends State<ItineraryMapScreen> {
  final Completer<GoogleMapController> _controllerCompleter = Completer();
  GoogleMapController? _mapController;

  late final List<_Pin> _allPins;
  late final List<LatLng> _routePoints; // straight-line fallback: day-dest order

  Set<Marker>   _markers   = {};
  Set<Polyline> _polylines = {};

  int  _selectedDay = 0;
  _Pin? _activePin;

  // key 0 = all-days route, key N = day-N route
  final Map<int, List<LatLng>> _routeCache = {};
  bool _fetchingRoute = false;

  // Category filters — only applied in Day-N view
  final Set<_PinKind> _visibleKinds = {
    _PinKind.hotel,
    _PinKind.attraction,
    _PinKind.restaurant,
  };

  // Day numbered markers (52 px circles)
  final Map<int, BitmapDescriptor> _dayIcons = {};

  // Attraction stop markers keyed "${stopNum}_${dayNum}" (38 px circles)
  final Map<String, BitmapDescriptor> _stopIcons = {};

  // Fallback icons for hotel / restaurant
  BitmapDescriptor _hotelIcon = BitmapDescriptor.defaultMarker;
  BitmapDescriptor _restIcon  = BitmapDescriptor.defaultMarker;

  static const _dayPalette = [
    Color(0xFF2176FF),
    Color(0xFF9B59B6),
    Color(0xFF40C9A2),
    Color(0xFFFF6B35),
    Color(0xFFFFD700),
    Color(0xFFFF7F7F),
  ];

  static const _catColors = <String, Color>{
    'beach':     Color(0xFF33A1FD),
    'nature':    Color(0xFF40C9A2),
    'temple':    Color(0xFFFFB347),
    'heritage':  Color(0xFFA3F7B5),
    'wildlife':  Color(0xFFFF7F7F),
    'viewpoint': Color(0xFF9B59B6),
    'culture':   Color(0xFFFFD700),
    'adventure': Color(0xFFFF6B35),
    'spiritual': Color(0xFFFFB347),
    'history':   Color(0xFFFFD700),
    'city':      Color(0xFFAAAAAA),
    'food':      Color(0xFFFF8C69),
    'waterfalls':Color(0xFF5BC8F5),
  };

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _parsePins();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadIcons();
      _rebuildOverlays();
      _fetchRoute(0); // fetch real road route for all-days overview
    });
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  // ── Data parsing ──────────────────────────────────────────────────────────

  void _parsePins() {
    final days = widget.itinerary['days'] as List? ?? [];
    final pins  = <_Pin>[];
    final route = <LatLng>[];

    for (final d in days) {
      final day     = d as Map<String, dynamic>;
      final dayNum  = day['day']      as int?    ?? 0;
      final baseLat = (day['base_lat'] as num?)?.toDouble();
      final baseLng = (day['base_lng'] as num?)?.toDouble();
      final baseName = day['base'] as String? ?? 'Day $dayNum';

      if (baseLat != null && baseLng != null) {
        final pos = LatLng(baseLat, baseLng);
        // Deduplicate consecutive identical destinations in the overview route
        if (route.isEmpty ||
            (route.last.latitude  - baseLat).abs() > 0.001 ||
            (route.last.longitude - baseLng).abs() > 0.001) {
          route.add(pos);
        }
        pins.add(_Pin(
          position: pos, kind: _PinKind.destination,
          name: baseName, day: dayNum,
          photoUrl: day['photo_url'] as String?,
        ));
      }

      final hotel = day['hotel'] as Map<String, dynamic>?;
      if (hotel != null && baseLat != null && baseLng != null) {
        double? lat = (hotel['lat'] as num?)?.toDouble();
        double? lng = (hotel['lng'] as num?)?.toDouble();
        if (!_coordsValid(lat, lng, baseLat, baseLng)) {
          lat = baseLat + 0.004; lng = baseLng + 0.004;
        }
        pins.add(_Pin(
          position: LatLng(lat!, lng!), kind: _PinKind.hotel,
          name: hotel['name'] as String? ?? 'Hotel', day: dayNum,
          rating: (hotel['rating'] as num?)?.toDouble(),
          priceOrFee: (hotel['price_per_night_lkr'] as num?)?.toDouble(),
          photoUrl: hotel['photo_url'] as String?,
        ));
      }

      for (final slot in [
        day['morning']   as List? ?? [],
        day['afternoon'] as List? ?? [],
      ]) {
        for (final a in slot) {
          final attr = a as Map<String, dynamic>;
          final lat  = (attr['lat'] as num?)?.toDouble();
          final lng  = (attr['lng'] as num?)?.toDouble();
          if (lat != null && lng != null) {
            pins.add(_Pin(
              position: LatLng(lat, lng), kind: _PinKind.attraction,
              name: attr['name'] as String? ?? 'Attraction', day: dayNum,
              category: (attr['category'] as String?)?.toLowerCase(),
              rating: (attr['rating'] as num?)?.toDouble(),
              priceOrFee: (attr['entry_fee_lkr'] as num?)?.toDouble(),
              photoUrl: attr['photo_url'] as String?,
              isFeeEntry: true,
            ));
          }
        }
      }

      for (final r in (day['restaurants'] as List? ?? [])) {
        final rest = r as Map<String, dynamic>;
        final lat  = (rest['lat'] as num?)?.toDouble();
        final lng  = (rest['lng'] as num?)?.toDouble();
        if (lat != null && lng != null) {
          pins.add(_Pin(
            position: LatLng(lat, lng), kind: _PinKind.restaurant,
            name: rest['name'] as String? ?? 'Restaurant', day: dayNum,
            category: 'food',
            rating: (rest['rating'] as num?)?.toDouble(),
            photoUrl: rest['photo_url'] as String?,
          ));
        }
      }
    }

    for (final r in (widget.itinerary['restaurants'] as List? ?? [])) {
      final rest = r as Map<String, dynamic>;
      final lat  = (rest['lat'] as num?)?.toDouble();
      final lng  = (rest['lng'] as num?)?.toDouble();
      if (lat != null && lng != null) {
        pins.add(_Pin(
          position: LatLng(lat, lng), kind: _PinKind.restaurant,
          name: rest['name'] as String? ?? 'Restaurant', day: 0,
          category: 'food',
          rating: (rest['rating'] as num?)?.toDouble(),
          photoUrl: rest['photo_url'] as String?,
        ));
      }
    }

    _allPins     = pins;
    _routePoints = route;
  }

  // ── Route fetching ────────────────────────────────────────────────────────

  Future<void> _fetchRoute(int day) async {
    if (_routeCache.containsKey(day)) {
      _rebuildOverlays();
      return;
    }
    if (!mounted) return;
    setState(() => _fetchingRoute = true);

    try {
      List<Map<String, dynamic>> locations;

      if (day == 0) {
        // All Days: deduplicated route points in order (no identical-coordinate duplicates
        // which cause the Directions API to return no polyline for origin==destination trips)
        final seen = <String>{};
        final uniquePts = <LatLng>[];
        for (final pt in _routePoints) {
          final key = '${pt.latitude.toStringAsFixed(4)}_${pt.longitude.toStringAsFixed(4)}';
          if (seen.add(key)) uniquePts.add(pt);
        }
        locations = uniquePts.asMap().entries.map((e) => {
          'lat': e.value.latitude,
          'lng': e.value.longitude,
          'name': 'Stop ${e.key + 1}',
        }).toList();
      } else {
        // Day N: base → attractions (parsed order = morning then afternoon) → hotel
        final dayPins = _allPins.where((p) => p.day == day).toList();
        final ordered = [
          ...dayPins.where((p) => p.kind == _PinKind.destination),
          ...dayPins.where((p) => p.kind == _PinKind.attraction),
          ...dayPins.where((p) => p.kind == _PinKind.hotel),
        ];
        locations = ordered
            .map((p) => {
                  'lat': p.position.latitude,
                  'lng': p.position.longitude,
                  'name': p.name,
                })
            .toList();
      }

      if (locations.length < 2) {
        if (mounted) setState(() => _fetchingRoute = false);
        return;
      }

      final result  = await ApiService.getTripDistance(locations);
      final encoded = result['route_polyline'] as String?;
      if (encoded != null && encoded.isNotEmpty && mounted) {
        _routeCache[day] = _decodePolyline(encoded);
      }
    } catch (_) {
      // Falls back to straight-line dashed route in _rebuildOverlays
    }

    if (mounted) {
      setState(() => _fetchingRoute = false);
      _rebuildOverlays();
    }
  }

  static List<LatLng> _decodePolyline(String encoded) {
    final result = <LatLng>[];
    int index = 0, len = encoded.length, lat = 0, lng = 0;
    while (index < len) {
      int shift = 0, b = 0, value = 0;
      do { b = encoded.codeUnitAt(index++) - 63; value |= (b & 0x1f) << shift; shift += 5; } while (b >= 0x20);
      lat += (value & 1) != 0 ? ~(value >> 1) : (value >> 1);
      shift = 0; value = 0;
      do { b = encoded.codeUnitAt(index++) - 63; value |= (b & 0x1f) << shift; shift += 5; } while (b >= 0x20);
      lng += (value & 1) != 0 ? ~(value >> 1) : (value >> 1);
      result.add(LatLng(lat / 1e5, lng / 1e5));
    }
    return result;
  }

  bool _coordsValid(double? lat, double? lng, double refLat, double refLng) {
    if (lat == null || lng == null) return false;
    const R = 6371.0;
    final dLat = (lat - refLat) * pi / 180;
    final dLng = (lng - refLng) * pi / 180;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(refLat * pi / 180) * cos(lat * pi / 180) * sin(dLng / 2) * sin(dLng / 2);
    return R * 2 * atan2(sqrt(a), sqrt(1 - a)) <= 50;
  }

  // ── Custom marker generation ──────────────────────────────────────────────

  Future<void> _loadIcons() async {
    _hotelIcon = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue);
    _restIcon  = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange);

    for (int i = 1; i <= _numDays; i++) {
      final color = _dayPalette[(i - 1) % _dayPalette.length];
      try {
        _dayIcons[i] = await _makeCircleMarker('$i', color, 52);
      } catch (_) {
        _dayIcons[i] = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet);
      }
    }
    if (mounted) setState(() {});
  }

  /// Pre-generates numbered stop markers (1..N) for a day's attractions.
  Future<void> _ensureStopIcons(int day) async {
    final accent  = _dayColor(day);
    final count   = _allPins.where((p) => p.day == day && p.kind == _PinKind.attraction).length;
    for (int i = 1; i <= count; i++) {
      final key = '${i}_$day';
      if (_stopIcons.containsKey(key)) continue;
      try {
        _stopIcons[key] = await _makeCircleMarker('$i', accent, 38);
      } catch (_) {
        _stopIcons[key] = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen);
      }
    }
  }

  Future<BitmapDescriptor> _makeCircleMarker(String label, Color fill, double sz) async {
    final recorder = ui.PictureRecorder();
    final canvas   = ui.Canvas(recorder, ui.Rect.fromLTWH(0, 0, sz, sz));
    final fontSize = sz * 0.35;

    // Shadow
    canvas.drawCircle(
      ui.Offset(sz / 2, sz / 2 + 2), sz / 2 - 1,
      ui.Paint()
        ..color      = const ui.Color(0x66000000)
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 4),
    );
    // Fill
    canvas.drawCircle(
      ui.Offset(sz / 2, sz / 2), sz / 2 - 2,
      ui.Paint()..color = ui.Color(fill.toARGB32()),
    );
    // White border
    canvas.drawCircle(
      ui.Offset(sz / 2, sz / 2), sz / 2 - 2,
      ui.Paint()
        ..color       = const ui.Color(0xFFFFFFFF)
        ..style       = ui.PaintingStyle.stroke
        ..strokeWidth = sz > 40 ? 3 : 2,
    );
    // Label
    final pb = ui.ParagraphBuilder(
      ui.ParagraphStyle(textAlign: ui.TextAlign.center, fontSize: fontSize),
    )
      ..pushStyle(ui.TextStyle(
        color: const ui.Color(0xFFFFFFFF),
        fontSize: fontSize,
        fontWeight: ui.FontWeight.w800,
      ))
      ..addText(label);
    final para = pb.build()..layout(ui.ParagraphConstraints(width: sz));
    canvas.drawParagraph(para, ui.Offset(0, (sz - para.height) / 2 - 1));

    final pic  = recorder.endRecording();
    final img  = await pic.toImage(sz.toInt(), sz.toInt());
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    return BitmapDescriptor.bytes(data!.buffer.asUint8List());
  }

  // ── Overlay builder ───────────────────────────────────────────────────────

  void _rebuildOverlays() {
    final markers   = <Marker>{};
    final polylines = <Polyline>{};

    if (_selectedDay == 0) {
      // ── All Days ──────────────────────────────────────────────────────────
      final destPins = _allPins
          .where((p) => p.kind == _PinKind.destination)
          .toList()
        ..sort((a, b) => a.day.compareTo(b.day));

      // Jitter overlapping destination markers so Day 1 is never hidden under Day 3
      final positions = _jitterPositions(destPins);

      for (final pin in destPins) {
        final pos = positions[pin.day] ?? pin.position;
        markers.add(Marker(
          markerId: MarkerId('dest_${pin.day}'),
          position: pos,
          icon: _dayIcons[pin.day] ??
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet),
          zIndexInt: _numDays - pin.day + 1, // Day 1 renders on top
          infoWindow: InfoWindow(title: 'Day ${pin.day}', snippet: pin.name),
          onTap: () {
            setState(() => _activePin = pin);
            _mapController?.animateCamera(CameraUpdate.newLatLng(pos));
          },
        ));
      }

      // Real road polyline if available, else dashed straight-line fallback
      final road = _routeCache[0];
      if (road != null && road.isNotEmpty) {
        polylines.add(Polyline(
          polylineId: const PolylineId('route'),
          points: road,
          color: const Color(0xFF2176FF),
          width: 6,
          jointType: JointType.round,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
        ));
      } else if (_routePoints.length > 1) {
        polylines.add(Polyline(
          polylineId: const PolylineId('route'),
          points: _routePoints,
          color: const Color(0xFF2176FF),
          width: 3,
          patterns: [PatternItem.dash(18), PatternItem.gap(10)],
          jointType: JointType.round,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
        ));
      }
    } else {
      // ── Day N ─────────────────────────────────────────────────────────────
      final accent  = _dayColor(_selectedDay);
      final dayPins = _allPins.where((p) => p.day == _selectedDay).toList();

      // Base destination — always visible, highest zIndex
      final destPin = dayPins.firstWhere(
        (p) => p.kind == _PinKind.destination,
        orElse: () => dayPins.first,
      );
      markers.add(Marker(
        markerId: MarkerId('dest_${destPin.day}'),
        position: destPin.position,
        icon: _dayIcons[destPin.day] ??
            BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet),
        zIndexInt: 5,
        infoWindow: InfoWindow(title: 'Day ${destPin.day} — Start', snippet: destPin.name),
        onTap: () {
          setState(() => _activePin = destPin);
          _mapController?.animateCamera(CameraUpdate.newLatLng(destPin.position));
        },
      ));

      // Hotel
      if (_visibleKinds.contains(_PinKind.hotel)) {
        for (final pin in dayPins.where((p) => p.kind == _PinKind.hotel)) {
          markers.add(Marker(
            markerId: MarkerId('hotel_${pin.day}_${pin.name}'),
            position: pin.position,
            icon: _hotelIcon,
            zIndexInt: 2,
            infoWindow: InfoWindow(title: 'Hotel', snippet: pin.name),
            onTap: () {
              setState(() => _activePin = pin);
              _mapController?.animateCamera(CameraUpdate.newLatLng(pin.position));
            },
          ));
        }
      }

      // Numbered attraction stops
      if (_visibleKinds.contains(_PinKind.attraction)) {
        final attractions = dayPins.where((p) => p.kind == _PinKind.attraction).toList();
        final total = attractions.length;
        for (int i = 0; i < total; i++) {
          final pin     = attractions[i];
          final stopNum = i + 1;
          final key     = '${stopNum}_${pin.day}';
          final icon    = _stopIcons[key] ??
              BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen);
          final catLabel = pin.category != null
              ? '${pin.category![0].toUpperCase()}${pin.category!.substring(1)}'
              : 'Attraction';
          markers.add(Marker(
            markerId: MarkerId('attr_${pin.day}_$i'),
            position: pin.position,
            icon: icon,
            zIndexInt: 3,
            infoWindow: InfoWindow(
              title: stopNum == total
                  ? 'Stop $stopNum / $total (Last) — $catLabel'
                  : 'Stop $stopNum / $total — $catLabel',
              snippet: pin.name,
            ),
            onTap: () {
              setState(() => _activePin = pin);
              _mapController?.animateCamera(CameraUpdate.newLatLng(pin.position));
            },
          ));
        }
      }

      // Restaurants
      if (_visibleKinds.contains(_PinKind.restaurant)) {
        for (final pin in dayPins.where((p) => p.kind == _PinKind.restaurant)) {
          markers.add(Marker(
            markerId: MarkerId('rest_${pin.day}_${pin.name}'),
            position: pin.position,
            icon: _restIcon,
            zIndexInt: 2,
            infoWindow: InfoWindow(title: 'Restaurant', snippet: pin.name),
            onTap: () {
              setState(() => _activePin = pin);
              _mapController?.animateCamera(CameraUpdate.newLatLng(pin.position));
            },
          ));
        }
      }

      // Real road route or dashed straight-line fallback
      final road = _routeCache[_selectedDay];
      if (road != null && road.isNotEmpty) {
        polylines.add(Polyline(
          polylineId: const PolylineId('day_route'),
          points: road,
          color: accent,
          width: 5,
          jointType: JointType.round,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
        ));
      } else {
        // Fallback: dashed line through base → attractions → hotel
        final flowPins = [
          destPin,
          ...dayPins.where((p) => p.kind == _PinKind.attraction),
          ...dayPins.where((p) => p.kind == _PinKind.hotel),
        ];
        if (flowPins.length > 1) {
          polylines.add(Polyline(
            polylineId: const PolylineId('day_route'),
            points: flowPins.map((p) => p.position).toList(),
            color: accent.withValues(alpha: 0.7),
            width: 3,
            patterns: [PatternItem.dash(14), PatternItem.gap(8)],
            jointType: JointType.round,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
          ));
        }
      }
    }

    setState(() {
      _markers   = markers;
      _polylines = polylines;
    });
  }

  /// Offset destination markers that share the same map tile so every day's
  /// numbered circle is visible (e.g. Day 1 and Day 3 both based in Colombo).
  Map<int, LatLng> _jitterPositions(List<_Pin> destPins) {
    const offset = 0.012; // ~1.3 km — large enough to be visually distinct at zoom 8
    final pos = <int, LatLng>{for (final p in destPins) p.day: p.position};
    final days = pos.keys.toList()..sort();
    for (int i = 0; i < days.length; i++) {
      for (int j = i + 1; j < days.length; j++) {
        final a = pos[days[i]]!;
        final b = pos[days[j]]!;
        if ((a.latitude  - b.latitude ).abs() < offset &&
            (a.longitude - b.longitude).abs() < offset) {
          pos[days[i]] = LatLng(a.latitude + offset, a.longitude);
        }
      }
    }
    return pos;
  }

  // ── Camera ────────────────────────────────────────────────────────────────

  Future<void> _fitBounds() async {
    final ctrl = _mapController;
    if (ctrl == null) return;

    if (_selectedDay != 0) {
      // Day N: centre on the base destination; user zooms to explore stops
      final dest = _allPins.firstWhere(
        (p) => p.day == _selectedDay && p.kind == _PinKind.destination,
        orElse: () => _allPins.first,
      );
      await ctrl.animateCamera(CameraUpdate.newLatLngZoom(dest.position, 13));
      return;
    }

    // All Days: fit all destination markers with extra padding for top overlay
    final dests = _allPins.where((p) => p.kind == _PinKind.destination).toList();
    if (dests.isEmpty) return;
    if (dests.length == 1) {
      await ctrl.animateCamera(CameraUpdate.newLatLngZoom(dests.first.position, 12));
      return;
    }

    double minLat = dests.first.position.latitude,  maxLat = minLat;
    double minLng = dests.first.position.longitude, maxLng = minLng;
    for (final p in dests) {
      if (p.position.latitude  < minLat) minLat = p.position.latitude;
      if (p.position.latitude  > maxLat) maxLat = p.position.latitude;
      if (p.position.longitude < minLng) minLng = p.position.longitude;
      if (p.position.longitude > maxLng) maxLng = p.position.longitude;
    }
    // Extra margin ensures markers aren't hidden under the top UI overlay
    await ctrl.animateCamera(CameraUpdate.newLatLngBounds(
      LatLngBounds(
        southwest: LatLng(minLat - 0.03, minLng - 0.02),
        northeast: LatLng(maxLat + 0.03, maxLng + 0.02),
      ),
      60.0,
    ));
  }

  int get _numDays => (widget.itinerary['days'] as List? ?? []).length;

  String get _currentDayTitle {
    if (_selectedDay == 0) return '$_numDays-Day Trip Map';
    final dest = _allPins
        .where((p) => p.kind == _PinKind.destination && p.day == _selectedDay)
        .firstOrNull;
    return 'Day $_selectedDay  •  ${dest?.name ?? ''}';
  }

  Color _dayColor(int day) => _dayPalette[(day - 1) % _dayPalette.length];

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          _buildMap(),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTopBar(),
                const SizedBox(height: 8),
                _buildDayFilter(),
                if (_selectedDay != 0) ...[
                  const SizedBox(height: 6),
                  _buildFilterChips(),
                ],
              ],
            ),
          ),
          if (_fetchingRoute) _buildLoadingBanner(),
          if (_selectedDay == 0 && !_fetchingRoute) _buildOverviewBanner(),
          if (_selectedDay != 0 && !_fetchingRoute) _buildLegend(),
          _buildZoomControls(),
          if (_activePin != null) _buildPinDetailSheet(_activePin!),
        ],
      ),
    );
  }

  // ── Map widget ────────────────────────────────────────────────────────────

  Widget _buildMap() {
    return GoogleMap(
      initialCameraPosition: const CameraPosition(
        target: LatLng(7.8731, 80.7718),
        zoom: 8.0,
      ),
      mapType: MapType.normal,
      markers: _markers,
      polylines: _polylines,
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      onMapCreated: (ctrl) {
        _mapController = ctrl;
        if (!_controllerCompleter.isCompleted) _controllerCompleter.complete(ctrl);
        Future.delayed(const Duration(milliseconds: 300), _fitBounds);
      },
      onTap: (_) => setState(() => _activePin = null),
    );
  }

  // ── Top bar ───────────────────────────────────────────────────────────────

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 42, height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF0E1320).withValues(alpha: 0.88),
                border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.4)),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 8)],
              ),
              child: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF33A1FD), size: 16),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFF0E1320).withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.3)),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 8)],
              ),
              child: Row(
                children: [
                  const Icon(Icons.map_outlined, color: Color(0xFF33A1FD), size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _currentDayTitle,
                      style: const TextStyle(
                          color: Color(0xFFFDFFFC), fontSize: 13, fontWeight: FontWeight.w700),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  GestureDetector(
                    onTap: _fitBounds,
                    child: const Icon(Icons.center_focus_strong, color: Color(0xFF33A1FD), size: 20),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Day filter chips ──────────────────────────────────────────────────────

  Widget _buildDayFilter() {
    return SizedBox(
      height: 38,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: _numDays + 1,
        itemBuilder: (_, i) {
          final selected = _selectedDay == i;
          final label    = i == 0 ? 'All Days' : 'Day $i';
          final accent   = i == 0 ? const Color(0xFF2176FF) : _dayColor(i);

          return GestureDetector(
            onTap: () {
              if (_selectedDay == i) return;
              setState(() { _selectedDay = i; _activePin = null; });
              _rebuildOverlays();
              Future.delayed(const Duration(milliseconds: 50), _fitBounds);
              if (i != 0) {
                // Generate numbered stop icons, then fetch real road route
                _ensureStopIcons(i).then((_) {
                  if (mounted) _rebuildOverlays();
                });
                _fetchRoute(i);
              }
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: selected
                    ? accent.withValues(alpha: 0.9)
                    : const Color(0xFF0E1320).withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected ? Colors.transparent : accent.withValues(alpha: 0.45),
                  width: selected ? 0 : 1.2,
                ),
                boxShadow: selected
                    ? [BoxShadow(color: accent.withValues(alpha: 0.35), blurRadius: 8, offset: const Offset(0, 2))]
                    : null,
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xFFCCCCCC),
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Category filter chips (Day N only) ────────────────────────────────────

  Widget _buildFilterChips() {
    return SizedBox(
      height: 34,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        children: [
          _filterChip(
            label: 'All',
            active: _visibleKinds.length == 3,
            color: const Color(0xFF888888),
            onTap: () {
              setState(() => _visibleKinds
                ..add(_PinKind.hotel)
                ..add(_PinKind.attraction)
                ..add(_PinKind.restaurant));
              _rebuildOverlays();
            },
          ),
          const SizedBox(width: 6),
          _filterChip(
            label: 'Hotels',
            active: _visibleKinds.contains(_PinKind.hotel),
            color: const Color(0xFF33A1FD),
            onTap: () {
              setState(() => _visibleKinds.contains(_PinKind.hotel)
                  ? _visibleKinds.remove(_PinKind.hotel)
                  : _visibleKinds.add(_PinKind.hotel));
              _rebuildOverlays();
            },
          ),
          const SizedBox(width: 6),
          _filterChip(
            label: 'Attractions',
            active: _visibleKinds.contains(_PinKind.attraction),
            color: const Color(0xFF40C9A2),
            onTap: () {
              setState(() => _visibleKinds.contains(_PinKind.attraction)
                  ? _visibleKinds.remove(_PinKind.attraction)
                  : _visibleKinds.add(_PinKind.attraction));
              _rebuildOverlays();
            },
          ),
          const SizedBox(width: 6),
          _filterChip(
            label: 'Restaurants',
            active: _visibleKinds.contains(_PinKind.restaurant),
            color: const Color(0xFFFF8C00),
            onTap: () {
              setState(() => _visibleKinds.contains(_PinKind.restaurant)
                  ? _visibleKinds.remove(_PinKind.restaurant)
                  : _visibleKinds.add(_PinKind.restaurant));
              _rebuildOverlays();
            },
          ),
        ],
      ),
    );
  }

  Widget _filterChip({
    required String label,
    required bool active,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? color.withValues(alpha: 0.2)
              : const Color(0xFF0E1320).withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active ? color : color.withValues(alpha: 0.3),
            width: active ? 1.4 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? color : const Color(0xFF888888),
            fontSize: 11,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  // ── Loading banner ────────────────────────────────────────────────────────

  Widget _buildLoadingBanner() {
    return Positioned(
      bottom: 24, left: 0, right: 0,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF0E1320).withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.4)),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 12, height: 12,
                child: CircularProgressIndicator(strokeWidth: 1.5, color: Color(0xFF33A1FD)),
              ),
              SizedBox(width: 8),
              Text('Loading road route…',
                  style: TextStyle(color: Color(0xFF33A1FD), fontSize: 11, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }

  // ── All-Days overview banner ──────────────────────────────────────────────

  Widget _buildOverviewBanner() {
    return Positioned(
      bottom: 24, left: 14, right: 14,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF0E1320).withValues(alpha: 0.93),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.3)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Row(
          children: [
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFF2176FF).withValues(alpha: 0.15),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.4)),
              ),
              child: const Icon(Icons.route_outlined, color: Color(0xFF33A1FD), size: 16),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Your trip route',
                      style: TextStyle(color: Color(0xFFFDFFFC), fontSize: 13, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(
                    'Blue line = real road path.  Tap Day 1 – Day $_numDays to see daily stops in order.',
                    style: const TextStyle(color: Color(0xFF888888), fontSize: 11, height: 1.4),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Day-N legend card ─────────────────────────────────────────────────────

  Widget _buildLegend() {
    final dayPins  = _allPins.where((p) => p.day == _selectedDay).toList();
    final hasHotel = dayPins.any((p) => p.kind == _PinKind.hotel)       && _visibleKinds.contains(_PinKind.hotel);
    final hasAttr  = dayPins.any((p) => p.kind == _PinKind.attraction)  && _visibleKinds.contains(_PinKind.attraction);
    final hasRest  = dayPins.any((p) => p.kind == _PinKind.restaurant)  && _visibleKinds.contains(_PinKind.restaurant);
    final accent   = _dayColor(_selectedDay);

    return Positioned(
      bottom: 24, left: 14,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
        decoration: BoxDecoration(
          color: const Color(0xFF0E1320).withValues(alpha: 0.93),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 10, offset: const Offset(0, 3))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _legendRow(accent, Icons.location_on, 'Start (Day $_selectedDay)'),
            if (hasAttr) ...[
              const SizedBox(height: 6),
              _legendRow(accent, Icons.circle_outlined, 'Stops 1 → N (numbered)'),
            ],
            if (hasHotel) ...[
              const SizedBox(height: 6),
              _legendRow(const Color(0xFF33A1FD), Icons.hotel_outlined, 'Hotel'),
            ],
            if (hasRest) ...[
              const SizedBox(height: 6),
              _legendRow(const Color(0xFFFF8C00), Icons.restaurant_outlined, 'Restaurant'),
            ],
            const SizedBox(height: 8),
            const Text('Tap any pin for details',
                style: TextStyle(color: Color(0xFF555566), fontSize: 9)),
          ],
        ),
      ),
    );
  }

  Widget _legendRow(Color color, IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 13),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 11, fontWeight: FontWeight.w600)),
      ],
    );
  }

  // ── Zoom controls ─────────────────────────────────────────────────────────

  Widget _buildZoomControls() {
    return Positioned(
      right: 14, bottom: 120,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _zoomButton(Icons.add,    () => _mapController?.animateCamera(CameraUpdate.zoomIn())),
          const SizedBox(height: 6),
          _zoomButton(Icons.remove, () => _mapController?.animateCamera(CameraUpdate.zoomOut())),
        ],
      ),
    );
  }

  Widget _zoomButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42, height: 42,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF0E1320).withValues(alpha: 0.88),
          border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.4)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 8)],
        ),
        child: Icon(icon, color: const Color(0xFF33A1FD), size: 20),
      ),
    );
  }

  // ── Pin detail bottom sheet ───────────────────────────────────────────────

  Widget _buildPinDetailSheet(_Pin pin) {
    final accentColor = switch (pin.kind) {
      _PinKind.destination => _selectedDay > 0 ? _dayColor(pin.day) : const Color(0xFF9B59B6),
      _PinKind.hotel       => const Color(0xFF2176FF),
      _PinKind.attraction  => _catColors[pin.category ?? ''] ?? const Color(0xFF40C9A2),
      _PinKind.restaurant  => const Color(0xFFFF8C00),
    };

    return Positioned(
      bottom: 0, left: 0, right: 0,
      child: GestureDetector(
        onVerticalDragEnd: (d) {
          if (d.primaryVelocity != null && d.primaryVelocity! > 200) {
            setState(() => _activePin = null);
          }
        },
        child: Container(
          margin: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF1A2035),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: accentColor.withValues(alpha: 0.5)),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.45), blurRadius: 24, offset: const Offset(0, -4))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 10),
                width: 36, height: 4,
                decoration: BoxDecoration(color: const Color(0xFF444444), borderRadius: BorderRadius.circular(2)),
              ),
              if (pin.photoUrl != null && pin.photoUrl!.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.network(
                      pin.photoUrl!,
                      height: 150, width: double.infinity, fit: BoxFit.cover,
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
                        _kindBadge(pin, accentColor),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            pin.name,
                            style: const TextStyle(
                                color: Color(0xFFFDFFFC), fontSize: 16,
                                fontWeight: FontWeight.w700, height: 1.2),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => setState(() => _activePin = null),
                          child: const Icon(Icons.close, color: Color(0xFF666666), size: 18),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 16, runSpacing: 6,
                      children: [
                        _metaChip(Icons.calendar_today_outlined, 'Day ${pin.day}', const Color(0xFF888888)),
                        if (pin.rating != null)
                          _metaChip(Icons.star_rounded, pin.rating!.toStringAsFixed(1), const Color(0xFFFFD700)),
                        if (pin.priceOrFee != null && pin.priceOrFee! > 0)
                          _metaChip(
                            pin.isFeeEntry ? Icons.local_activity_outlined : Icons.hotel_outlined,
                            pin.isFeeEntry
                                ? 'Entry: LKR ${_fmt(pin.priceOrFee!)}'
                                : 'LKR ${_fmt(pin.priceOrFee!)}/night',
                            const Color(0xFF40C9A2),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Open in Google Maps
                    GestureDetector(
                      onTap: () async {
                        final lat = pin.position.latitude;
                        final lng = pin.position.longitude;
                        final uri = Uri.parse(
                          'https://www.google.com/maps/search/?api=1&query=$lat,$lng',
                        );
                        try {
                          if (await canLaunchUrl(uri)) {
                            await launchUrl(uri, mode: LaunchMode.externalApplication);
                          }
                        } catch (_) {}
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: accentColor.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.map_outlined, color: accentColor, size: 15),
                            const SizedBox(width: 6),
                            Text('Open in Google Maps',
                                style: TextStyle(color: accentColor, fontSize: 12, fontWeight: FontWeight.w700)),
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

  Widget _kindBadge(_Pin pin, Color color) {
    final (label, icon) = switch (pin.kind) {
      _PinKind.destination => ('Destination', Icons.location_on_outlined),
      _PinKind.hotel       => ('Hotel',       Icons.hotel_outlined),
      _PinKind.attraction  => (
          () { final c = pin.category ?? 'Attraction'; return c[0].toUpperCase() + c.substring(1); }(),
          Icons.attractions_outlined,
        ),
      _PinKind.restaurant => ('Restaurant', Icons.restaurant_outlined),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 12),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _metaChip(IconData icon, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 13),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
      ],
    );
  }

  String _fmt(double v) => v
      .toStringAsFixed(0)
      .replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
}
