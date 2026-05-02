import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

// ── Data model ────────────────────────────────────────────────────────────────

enum _PinKind { destination, hotel, attraction }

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
  final _mapController = MapController();
  late final List<_Pin> _allPins;
  late final List<LatLng> _routePoints;
  int _selectedDay = 0; // 0 = all days
  _Pin? _activePin;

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

  static const _catIcons = <String, IconData>{
    'beach': Icons.beach_access_outlined,
    'nature': Icons.park_outlined,
    'temple': Icons.temple_hindu_outlined,
    'heritage': Icons.account_balance_outlined,
    'wildlife': Icons.pets_outlined,
    'viewpoint': Icons.landscape_outlined,
    'culture': Icons.museum_outlined,
    'adventure': Icons.hiking_outlined,
    'spiritual': Icons.temple_buddhist_outlined,
    'history': Icons.history_edu_outlined,
    'city': Icons.location_city_outlined,
    'food': Icons.restaurant_outlined,
    'waterfalls': Icons.water_outlined,
  };

  @override
  void initState() {
    super.initState();
    _parsePins();
    WidgetsBinding.instance.addPostFrameCallback((_) => _fitBounds());
  }

  @override
  void dispose() {
    _mapController.dispose();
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
        // Only advance route when we move to a new location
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

        // Validate: if missing or >50 km from the day's destination, fall back
        // to a tiny offset from the destination pin so it's still visually distinct.
        bool coordsOk = false;
        if (lat != null && lng != null) {
          const dist = Distance();
          final km = dist.as(
            LengthUnit.Kilometer,
            LatLng(baseLat, baseLng),
            LatLng(lat, lng),
          );
          coordsOk = km <= 50;
        }
        if (!coordsOk) {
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
    }

    _allPins = pins;
    _routePoints = route;
  }

  void _fitBounds() {
    final points = _visiblePins.map((p) => p.position).toList();
    if (points.isEmpty) return;
    if (points.length == 1) {
      _mapController.move(points.first, 13.0);
      return;
    }
    try {
      final bounds = LatLngBounds.fromPoints(points);
      _mapController.fitCamera(
        CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(64)),
      );
    } catch (_) {
      _mapController.move(points.first, 9.0);
    }
  }

  List<_Pin> get _visiblePins =>
      _selectedDay == 0 ? _allPins : _allPins.where((p) => p.day == _selectedDay).toList();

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
    final visible = _visiblePins;
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: const LatLng(7.8731, 80.7718), // Sri Lanka centre
        initialZoom: 8.0,
        minZoom: 5,
        maxZoom: 18,
        onTap: (tapPos, point) => setState(() => _activePin = null),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.travellanka.app',
        ),
        // Route line — always show full route as context
        if (_routePoints.length > 1)
          PolylineLayer(polylines: [
            Polyline(
              points: _routePoints,
              color: const Color(0xFF2176FF).withValues(alpha: 0.55),
              strokeWidth: 3.5,
            ),
          ]),
        // Markers: attractions bottom, hotels middle, destinations on top
        MarkerLayer(
          markers: [
            ...visible.where((p) => p.kind == _PinKind.attraction).map(_buildMarker),
            ...visible.where((p) => p.kind == _PinKind.hotel).map(_buildMarker),
            ...visible.where((p) => p.kind == _PinKind.destination).map(_buildMarker),
          ],
        ),
      ],
    );
  }

  Marker _buildMarker(_Pin pin) {
    final isActive = _activePin == pin;
    final size = switch (pin.kind) {
      _PinKind.destination => isActive ? 50.0 : 42.0,
      _PinKind.hotel => isActive ? 38.0 : 32.0,
      _PinKind.attraction => isActive ? 34.0 : 26.0,
    };
    return Marker(
      point: pin.position,
      width: size,
      height: size,
      child: GestureDetector(
        onTap: () {
          setState(() => _activePin = pin);
          _mapController.move(
            pin.position,
            _mapController.camera.zoom < 12 ? 12 : _mapController.camera.zoom,
          );
        },
        child: _pinWidget(pin, isActive),
      ),
    );
  }

  Widget _pinWidget(_Pin pin, bool isActive) {
    switch (pin.kind) {
      case _PinKind.destination:
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [Color(0xFF2176FF), Color(0xFF33A1FD)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: Colors.white, width: isActive ? 2.5 : 2.0),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2176FF).withValues(alpha: isActive ? 0.9 : 0.55),
                blurRadius: isActive ? 14 : 8,
                spreadRadius: isActive ? 2 : 0,
              ),
            ],
          ),
          child: Center(
            child: Text(
              'D${pin.day}',
              style: TextStyle(
                color: Colors.white,
                fontSize: isActive ? 13 : 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        );

      case _PinKind.hotel:
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF40C9A2),
            border: Border.all(color: Colors.white, width: isActive ? 2.0 : 1.5),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF40C9A2).withValues(alpha: isActive ? 0.8 : 0.5),
                blurRadius: isActive ? 12 : 6,
              ),
            ],
          ),
          child: Icon(Icons.hotel, color: Colors.white, size: isActive ? 16 : 13),
        );

      case _PinKind.attraction:
        final cat = pin.category ?? '';
        final color = _catColors[cat] ?? const Color(0xFF888888);
        final icon = _catIcons[cat] ?? Icons.attractions_outlined;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: Border.all(color: Colors.white, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: isActive ? 0.8 : 0.5),
                blurRadius: isActive ? 10 : 5,
              ),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: isActive ? 16 : 12),
        );
    }
  }

  // ── Top bar ───────────────────────────────────────────────────────────────

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      child: Row(
        children: [
          // Back button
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
          // Title bar
          Expanded(
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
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
                  // Re-centre button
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
              _fitBounds();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              margin: const EdgeInsets.only(right: 8),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.2),
                    blurRadius: 4,
                  ),
                ],
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xFFCCCCCC),
                  fontSize: 12,
                  fontWeight:
                      selected ? FontWeight.w700 : FontWeight.w500,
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
      _PinKind.destination => const Color(0xFF2176FF),
      _PinKind.hotel => const Color(0xFF40C9A2),
      _PinKind.attraction =>
        _catColors[pin.category ?? ''] ?? const Color(0xFF2176FF),
    };

    return Positioned(
      bottom: 0,
      left: 0,
      right: 0,
      child: GestureDetector(
        // Swipe down to dismiss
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
              // Drag handle
              Container(
                margin: const EdgeInsets.only(top: 10),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF444444),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Photo (if available)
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
                    // Kind badge + Name + close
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
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            child: const Icon(Icons.close,
                                color: Color(0xFF666666), size: 18),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Meta row: day / rating / price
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
          _catIcons[pin.category ?? ''] ?? Icons.attractions_outlined,
        ),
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
      .replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
}
