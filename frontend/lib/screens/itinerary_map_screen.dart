import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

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
  late final List<LatLng> _routePoints;

  Set<Marker> _markers = {};
  Set<Polyline> _polylines = {};

  int _selectedDay = 0;
  _Pin? _activePin;

  // Marker icons built once after first frame
  BitmapDescriptor _destIcon = BitmapDescriptor.defaultMarker;
  BitmapDescriptor _hotelIcon = BitmapDescriptor.defaultMarker;
  BitmapDescriptor _attrIcon = BitmapDescriptor.defaultMarker;
  BitmapDescriptor _restaurantIcon = BitmapDescriptor.defaultMarker;

  static const _catColors = <String, Color>{
    'beach': Color(0xFF33A1FD),
    'nature': Color(0xFF40C9A2),
    'temple': Color(0xFFFFB347),
    'heritage': Color(0xFFA3F7B5),
    'wildlife': Color(0xFFFF7F7F),
    'viewpoint': Color(0xFF9B59B6),
    'culture': Color(0xFFFFD700),
    'adventure': Color(0xFFFF6B35),
    'spiritual': Color(0xFFFFB347),
    'history': Color(0xFFFFD700),
    'city': Color(0xFFAAAAAA),
    'food': Color(0xFFFF8C69),
    'waterfalls': Color(0xFF5BC8F5),
  };

  @override
  void initState() {
    super.initState();
    _parsePins();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadIcons();
      _rebuildOverlays();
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
        pins.add(_Pin(
          position: pos,
          kind: _PinKind.destination,
          name: baseName,
          day: dayNum,
        ));
      }

      // Hotel
      final hotel = day['hotel'] as Map<String, dynamic>?;
      if (hotel != null && baseLat != null && baseLng != null) {
        double? lat = (hotel['lat'] as num?)?.toDouble();
        double? lng = (hotel['lng'] as num?)?.toDouble();

        if (!_coordsValid(lat, lng, baseLat, baseLng)) {
          lat = baseLat + 0.004;
          lng = baseLng + 0.004;
        }
        pins.add(_Pin(
          position: LatLng(lat!, lng!),
          kind: _PinKind.hotel,
          name: hotel['name'] as String? ?? 'Hotel',
          day: dayNum,
          rating: (hotel['rating'] as num?)?.toDouble(),
          priceOrFee: (hotel['price_per_night_lkr'] as num?)?.toDouble(),
          photoUrl: hotel['photo_url'] as String?,
          isFeeEntry: false,
        ));
      }

      // Attractions
      for (final slot in [
        day['morning'] as List? ?? [],
        day['afternoon'] as List? ?? [],
      ]) {
        for (final a in slot) {
          final attr = a as Map<String, dynamic>;
          final lat = (attr['lat'] as num?)?.toDouble();
          final lng = (attr['lng'] as num?)?.toDouble();
          if (lat != null && lng != null) {
            pins.add(_Pin(
              position: LatLng(lat, lng),
              kind: _PinKind.attraction,
              name: attr['name'] as String? ?? 'Attraction',
              day: dayNum,
              category: (attr['category'] as String?)?.toLowerCase(),
              rating: (attr['rating'] as num?)?.toDouble(),
              priceOrFee: (attr['entry_fee_lkr'] as num?)?.toDouble(),
              photoUrl: attr['photo_url'] as String?,
              isFeeEntry: true,
            ));
          }
        }
      }

      // Restaurants per day (populated by smart-planner or enriched itineraries)
      for (final r in (day['restaurants'] as List? ?? [])) {
        final rest = r as Map<String, dynamic>;
        final lat = (rest['lat'] as num?)?.toDouble();
        final lng = (rest['lng'] as num?)?.toDouble();
        if (lat != null && lng != null) {
          pins.add(_Pin(
            position: LatLng(lat, lng),
            kind: _PinKind.restaurant,
            name: rest['name'] as String? ?? 'Restaurant',
            day: dayNum,
            category: 'food',
            rating: (rest['rating'] as num?)?.toDouble(),
            photoUrl: rest['photo_url'] as String?,
          ));
        }
      }
    }

    // Top-level restaurants list (smart-planner / nearby response)
    for (final r in (widget.itinerary['restaurants'] as List? ?? [])) {
      final rest = r as Map<String, dynamic>;
      final lat = (rest['lat'] as num?)?.toDouble();
      final lng = (rest['lng'] as num?)?.toDouble();
      if (lat != null && lng != null) {
        pins.add(_Pin(
          position: LatLng(lat, lng),
          kind: _PinKind.restaurant,
          name: rest['name'] as String? ?? 'Restaurant',
          day: 0,
          category: 'food',
          rating: (rest['rating'] as num?)?.toDouble(),
          photoUrl: rest['photo_url'] as String?,
        ));
      }
    }

    _allPins = pins;
    _routePoints = route;
  }

  bool _coordsValid(double? lat, double? lng, double refLat, double refLng) {
    if (lat == null || lng == null) return false;
    const R = 6371.0;
    final dLat = (lat - refLat) * pi / 180;
    final dLng = (lng - refLng) * pi / 180;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(refLat * pi / 180) * cos(lat * pi / 180) * sin(dLng / 2) * sin(dLng / 2);
    final km = R * 2 * atan2(sqrt(a), sqrt(1 - a));
    return km <= 50;
  }

  // ── Icons ─────────────────────────────────────────────────────────────────

  Future<void> _loadIcons() async {
    // Colours per spec: destination=violet, hotels=blue, attractions=green, restaurants=orange
    _destIcon = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueViolet);
    _hotelIcon = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue);
    _attrIcon = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen);
    _restaurantIcon = BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange);
    if (mounted) setState(() {});
  }

  // ── Overlay builders ──────────────────────────────────────────────────────

  void _rebuildOverlays() {
    final visible = _selectedDay == 0
        ? _allPins
        : _allPins.where((p) => p.day == _selectedDay).toList();

    final markers = <Marker>{};
    for (final pin in visible) {
      final id = MarkerId('${pin.kind.name}_${pin.day}_${pin.name}');
      markers.add(Marker(
        markerId: id,
        position: pin.position,
        icon: switch (pin.kind) {
          _PinKind.destination => _destIcon,
          _PinKind.hotel => _hotelIcon,
          _PinKind.attraction => _attrIcon,
          _PinKind.restaurant => _restaurantIcon,
        },
        infoWindow: InfoWindow.noText,
        onTap: () {
          setState(() => _activePin = pin);
          _mapController?.animateCamera(
            CameraUpdate.newLatLng(pin.position),
          );
        },
      ));
    }

    final polylines = <Polyline>{};
    if (_routePoints.length > 1) {
      final routeVisible = _selectedDay == 0
          ? _routePoints
          : _allPins
              .where((p) => p.kind == _PinKind.destination && p.day == _selectedDay)
              .map((p) => p.position)
              .toList();
      if (routeVisible.length > 1) {
        polylines.add(Polyline(
          polylineId: const PolylineId('route'),
          points: routeVisible,
          color: const Color(0xFF2176FF).withValues(alpha: 0.7),
          width: 4,
          patterns: [],
        ));
      }
    }

    setState(() {
      _markers = markers;
      _polylines = polylines;
    });
  }

  // ── Camera ────────────────────────────────────────────────────────────────

  Future<void> _fitBounds() async {
    final ctrl = _mapController;
    if (ctrl == null) return;

    final visible = _selectedDay == 0
        ? _allPins
        : _allPins.where((p) => p.day == _selectedDay).toList();
    if (visible.isEmpty) return;

    if (visible.length == 1) {
      await ctrl.animateCamera(CameraUpdate.newLatLngZoom(visible.first.position, 13));
      return;
    }

    double minLat = visible.first.position.latitude;
    double maxLat = minLat;
    double minLng = visible.first.position.longitude;
    double maxLng = minLng;

    for (final p in visible) {
      if (p.position.latitude < minLat) minLat = p.position.latitude;
      if (p.position.latitude > maxLat) maxLat = p.position.latitude;
      if (p.position.longitude < minLng) minLng = p.position.longitude;
      if (p.position.longitude > maxLng) maxLng = p.position.longitude;
    }

    await ctrl.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(minLat, minLng),
          northeast: LatLng(maxLat, maxLng),
        ),
        64.0,
      ),
    );
  }

  int get _numDays => (widget.itinerary['days'] as List? ?? []).length;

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
              ],
            ),
          ),
          if (_activePin != null) _buildPinDetailSheet(_activePin!),
        ],
      ),
    );
  }

  // ── Map ───────────────────────────────────────────────────────────────────

  Widget _buildMap() {
    return GoogleMap(
      initialCameraPosition: const CameraPosition(
        target: LatLng(7.8731, 80.7718), // Sri Lanka centre
        zoom: 8.0,
      ),
      mapType: MapType.normal,
      markers: _markers,
      polylines: _polylines,
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      onMapCreated: (ctrl) {
        _mapController = ctrl;
        if (!_controllerCompleter.isCompleted) {
          _controllerCompleter.complete(ctrl);
        }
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
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF0E1320).withValues(alpha: 0.88),
                border: Border.all(
                    color: const Color(0xFF2176FF).withValues(alpha: 0.4)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: const Icon(Icons.arrow_back_ios_new,
                  color: Color(0xFF33A1FD), size: 16),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFF0E1320).withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: const Color(0xFF2176FF).withValues(alpha: 0.3)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.3),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: Row(
                children: [
                  const Icon(Icons.map_outlined,
                      color: Color(0xFF33A1FD), size: 16),
                  const SizedBox(width: 8),
                  Text(
                    '$_numDays-Day Trip Map',
                    style: const TextStyle(
                      color: Color(0xFFFDFFFC),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: _fitBounds,
                    child: const Icon(Icons.center_focus_strong,
                        color: Color(0xFF33A1FD), size: 20),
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
          final label = i == 0 ? 'All Days' : 'Day $i';
          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedDay = i;
                _activePin = null;
              });
              _rebuildOverlays();
              Future.delayed(const Duration(milliseconds: 50), _fitBounds);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                gradient: selected
                    ? const LinearGradient(
                        colors: [Color(0xFF2176FF), Color(0xFF33A1FD)])
                    : null,
                color: selected
                    ? null
                    : const Color(0xFF0E1320).withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected
                      ? Colors.transparent
                      : const Color(0xFF2176FF).withValues(alpha: 0.4),
                ),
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

  // ── Pin detail bottom sheet ───────────────────────────────────────────────

  Widget _buildPinDetailSheet(_Pin pin) {
    final accentColor = switch (pin.kind) {
      _PinKind.destination => const Color(0xFF9B59B6),
      _PinKind.hotel => const Color(0xFF2176FF),
      _PinKind.attraction =>
        _catColors[pin.category ?? ''] ?? const Color(0xFF40C9A2),
      _PinKind.restaurant => const Color(0xFFFF8C00),
    };

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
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
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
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
                  color: const Color(0xFF444444),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              if (pin.photoUrl != null && pin.photoUrl!.isNotEmpty)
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
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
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
                              color: Color(0xFFFDFFFC),
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => setState(() => _activePin = null),
                          child: const Icon(Icons.close,
                              color: Color(0xFF666666), size: 18),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 16,
                      runSpacing: 6,
                      children: [
                        _metaChip(
                          Icons.calendar_today_outlined,
                          'Day ${pin.day}',
                          const Color(0xFF888888),
                        ),
                        if (pin.rating != null)
                          _metaChip(
                            Icons.star_rounded,
                            pin.rating!.toStringAsFixed(1),
                            const Color(0xFFFFD700),
                          ),
                        if (pin.priceOrFee != null && pin.priceOrFee! > 0)
                          _metaChip(
                            pin.isFeeEntry
                                ? Icons.local_activity_outlined
                                : Icons.hotel_outlined,
                            pin.isFeeEntry
                                ? 'Entry: LKR ${_fmt(pin.priceOrFee!)}'
                                : 'LKR ${_fmt(pin.priceOrFee!)}/night',
                            const Color(0xFF40C9A2),
                          ),
                      ],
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
      _PinKind.hotel => ('Hotel', Icons.hotel_outlined),
      _PinKind.attraction => (
          () {
            final c = pin.category ?? 'attraction';
            return c[0].toUpperCase() + c.substring(1);
          }(),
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
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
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
        Text(label,
            style: TextStyle(
                color: color, fontSize: 12, fontWeight: FontWeight.w600)),
      ],
    );
  }

  String _fmt(double v) => v
      .toStringAsFixed(0)
      .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
}
