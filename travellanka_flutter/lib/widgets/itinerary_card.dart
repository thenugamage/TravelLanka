import 'dart:math' show min, max;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class ItineraryCard extends StatefulWidget {
  final Map<String, dynamic> data;
  const ItineraryCard({super.key, required this.data});

  @override
  State<ItineraryCard> createState() => _ItineraryCardState();
}

class _ItineraryCardState extends State<ItineraryCard> {
  int _selectedDay = 0;
  bool _showBreakdown = false;

  // Build a lookup: (fromBase, toBase) → ItineraryLeg map
  Map<String, Map<String, dynamic>> _buildLegLookup(List legs) {
    final lookup = <String, Map<String, dynamic>>{};
    for (final leg in legs) {
      final l = leg as Map<String, dynamic>;
      final key = '${l['from_place']}|${l['to_place']}';
      lookup[key] = l;
    }
    return lookup;
  }

  @override
  Widget build(BuildContext context) {
    final days = widget.data['days'] as List? ?? [];
    final legs = widget.data['legs'] as List? ?? [];
    final totalCost = (widget.data['total_cost_lkr'] as num?)?.toDouble() ?? 0;
    final remaining = (widget.data['remaining_budget_lkr'] as num?)?.toDouble() ?? 0;
    final budget = totalCost + remaining;
    final breakdown = widget.data['cost_breakdown'] as Map<String, dynamic>?;
    final feedback = widget.data['feedback'] as String?;
    final isOver = remaining < 0;
    final legLookup = _buildLegLookup(legs);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1A2035),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isOver
              ? Colors.red.withValues(alpha: 0.5)
              : const Color(0xFF2176FF).withValues(alpha: 0.4),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(totalCost, budget, remaining, isOver, days.length),
          if (days.isNotEmpty) ...[
            _buildDayTabs(days),
            _buildDayContent(days, legLookup),
          ],
          if (breakdown != null) _buildCostBreakdown(breakdown),
          if (feedback != null && feedback.isNotEmpty) _buildFeedback(feedback),
        ],
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────────────────

  Widget _buildHeader(
      double total, double budget, double remaining, bool isOver, int numDays) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isOver
              ? [const Color(0xFF3A1A1A), const Color(0xFF2A1515)]
              : [const Color(0xFF1A2A40), const Color(0xFF152235)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.map_outlined, color: Color(0xFF33A1FD), size: 18),
              const SizedBox(width: 8),
              Text(
                '$numDays-Day Sri Lanka Itinerary',
                style: const TextStyle(
                  color: Color(0xFFFDFFFC),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              _statusBadge(isOver),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: isOver ? 1.0 : (total / budget).clamp(0.0, 1.0),
              backgroundColor: const Color(0xFF2176FF).withValues(alpha: 0.18),
              valueColor: AlwaysStoppedAnimation<Color>(
                isOver ? Colors.redAccent : const Color(0xFF40C9A2),
              ),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total: LKR ${_fmt(total)}',
                style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 12),
              ),
              Text(
                isOver
                    ? 'Over by LKR ${_fmt(remaining.abs())}'
                    : 'Remaining: LKR ${_fmt(remaining)}',
                style: TextStyle(
                  color: isOver ? Colors.redAccent : const Color(0xFF40C9A2),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusBadge(bool isOver) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isOver
            ? Colors.red.withValues(alpha: 0.15)
            : const Color(0xFF40C9A2).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isOver ? Colors.redAccent : const Color(0xFF40C9A2),
          width: 0.8,
        ),
      ),
      child: Text(
        isOver ? 'Over Budget' : 'Within Budget',
        style: TextStyle(
          color: isOver ? Colors.redAccent : const Color(0xFF40C9A2),
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  // ── Day tabs ──────────────────────────────────────────────────────────────

  Widget _buildDayTabs(List days) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      child: Row(
        children: List.generate(days.length, (i) {
          final day = days[i] as Map<String, dynamic>;
          final selected = _selectedDay == i;
          return GestureDetector(
            onTap: () => setState(() => _selectedDay = i),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                gradient: selected
                    ? const LinearGradient(
                        colors: [Color(0xFF2176FF), Color(0xFF33A1FD)],
                      )
                    : null,
                color: selected
                    ? null
                    : const Color(0xFF2176FF).withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected
                      ? Colors.transparent
                      : const Color(0xFF2176FF).withValues(alpha: 0.3),
                ),
              ),
              child: Text(
                'Day ${day['day']}',
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xFFCCCCCC),
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ── Day content ───────────────────────────────────────────────────────────

  Widget _buildDayContent(List days, Map<String, Map<String, dynamic>> legLookup) {
    final day = days[_selectedDay] as Map<String, dynamic>;
    final base = day['base'] as String? ?? '';
    final hotel = day['hotel'] as Map<String, dynamic>?;
    final morning = day['morning'] as List? ?? [];
    final afternoon = day['afternoon'] as List? ?? [];
    final evening = day['evening'] as String? ?? '';
    final dayCost = (day['day_cost_lkr'] as num?)?.toDouble() ?? 0;

    // Find the incoming travel leg for this day (from previous day's base)
    Map<String, dynamic>? incomingLeg;
    if (_selectedDay > 0) {
      final prevBase = (days[_selectedDay - 1] as Map<String, dynamic>)['base'] as String? ?? '';
      incomingLeg = legLookup['$prevBase|$base'];
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (incomingLeg != null) ...[
            _buildTravelLeg(incomingLeg),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              const Icon(Icons.location_on, color: Color(0xFF33A1FD), size: 15),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  base,
                  style: const TextStyle(
                    color: Color(0xFFFDFFFC),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                'LKR ${_fmt(dayCost)}',
                style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (hotel != null) _buildHotelCard(hotel),
          _buildDayMap(day),
          const SizedBox(height: 8),
          if (morning.isNotEmpty) ...[
            _timeLabel('🌅  Morning'),
            ...morning.map((a) => _attractionTile(a as Map<String, dynamic>)),
          ],
          if (afternoon.isNotEmpty) ...[
            _timeLabel('☀️  Afternoon'),
            ...afternoon.map((a) => _attractionTile(a as Map<String, dynamic>)),
          ],
          if (evening.isNotEmpty) ...[
            _timeLabel('🌙  Evening'),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 2),
              child: Text(
                evening,
                style: const TextStyle(
                    color: Color(0xFFCCCCCC), fontSize: 12, height: 1.4),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Hotel card with photo ─────────────────────────────────────────────────

  Widget _buildHotelCard(Map<String, dynamic> hotel) {
    final name = hotel['name'] as String? ?? 'Hotel';
    final price = (hotel['price_per_night_lkr'] as num?)?.toDouble();
    final rating = (hotel['rating'] as num?)?.toDouble();
    final photoUrl = hotel['photo_url'] as String?;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0E1320),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: const Color(0xFFA3F7B5).withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (photoUrl != null && photoUrl.isNotEmpty)
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(12)),
              child: Image.network(
                photoUrl,
                height: 110,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                const Icon(Icons.hotel,
                    color: Color(0xFFA3F7B5), size: 15),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                        color: Color(0xFFE6E6E6),
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  ),
                ),
                if (rating != null) ...[
                  const Icon(Icons.star_rounded,
                      color: Color(0xFFFFD700), size: 12),
                  const SizedBox(width: 2),
                  Text(rating.toStringAsFixed(1),
                      style: const TextStyle(
                          color: Color(0xFFCCCCCC), fontSize: 11)),
                  const SizedBox(width: 8),
                ],
                if (price != null)
                  Text(
                    'LKR ${_fmt(price)}/night',
                    style: const TextStyle(
                        color: Color(0xFF40C9A2),
                        fontSize: 11,
                        fontWeight: FontWeight.w600),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Attraction tile with category badge ───────────────────────────────────

  static const _catIcons = <String, IconData>{
    'beach': Icons.beach_access_outlined,
    'nature': Icons.park_outlined,
    'temple': Icons.temple_hindu_outlined,
    'heritage': Icons.account_balance_outlined,
    'wildlife': Icons.pets_outlined,
    'viewpoint': Icons.landscape_outlined,
    'culture': Icons.museum_outlined,
    'adventure': Icons.hiking_outlined,
  };

  static const _catColors = <String, Color>{
    'beach': Color(0xFF33A1FD),
    'nature': Color(0xFF40C9A2),
    'temple': Color(0xFFFFB347),
    'heritage': Color(0xFFA3F7B5),
    'wildlife': Color(0xFFFF7F7F),
    'viewpoint': Color(0xFF9B59B6),
    'culture': Color(0xFFFFD700),
    'adventure': Color(0xFFFF6B35),
  };

  Widget _attractionTile(Map<String, dynamic> a) {
    final name = a['name'] as String? ?? '';
    final cat = (a['category'] as String? ?? 'attraction').toLowerCase();
    final icon = _catIcons[cat] ?? Icons.attractions_outlined;
    final color = _catColors[cat] ?? const Color(0xFF33A1FD);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.12),
            ),
            child: Icon(icon, color: color, size: 14),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              name,
              style: const TextStyle(
                  color: Color(0xFFE6E6E6), fontSize: 12),
            ),
          ),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              cat,
              style: TextStyle(color: color, fontSize: 9),
            ),
          ),
        ],
      ),
    );
  }

  // ── Day map ───────────────────────────────────────────────────────────────

  Widget _buildDayMap(Map<String, dynamic> day) =>
      _DayMapView(key: ValueKey(day['day']), day: day);

  Widget _buildTravelLeg(Map<String, dynamic> leg) {
    final from = leg['from_place'] as String? ?? '';
    final to = leg['to_place'] as String? ?? '';
    final type = (leg['transport_type'] as String? ?? 'bus').toLowerCase();
    final hours = (leg['duration_hours'] as num?)?.toDouble() ?? 0;
    final cost = (leg['cost_lkr'] as num?)?.toDouble() ?? 0;

    final icon = type.contains('train')
        ? Icons.train_outlined
        : type.contains('tuk')
            ? Icons.electric_rickshaw_outlined
            : Icons.directions_bus_outlined;

    final mins = (hours * 60).round();
    final durLabel = mins < 60 ? '${mins}min' : '${hours.toStringAsFixed(1)}h';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF0E1320),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: const Color(0xFF33A1FD).withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF33A1FD), size: 14),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '$from → $to',
              style: const TextStyle(
                  color: Color(0xFFCCCCCC),
                  fontSize: 11,
                  fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$durLabel  •  LKR ${_fmt(cost)}',
            style: const TextStyle(color: Color(0xFF888888), fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _timeLabel(String label) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 3),
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFF40C9A2),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      );

  // ── Cost breakdown ────────────────────────────────────────────────────────

  Widget _buildCostBreakdown(Map<String, dynamic> bd) {
    return GestureDetector(
      onTap: () => setState(() => _showBreakdown = !_showBreakdown),
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 4, 14, 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF2176FF).withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(Icons.bar_chart,
                    color: Color(0xFF33A1FD), size: 14),
                const SizedBox(width: 6),
                const Text('Cost Breakdown',
                    style: TextStyle(
                        color: Color(0xFFCCCCCC),
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
                const Spacer(),
                Icon(
                  _showBreakdown
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  color: const Color(0xFF33A1FD),
                  size: 16,
                ),
              ],
            ),
            if (_showBreakdown) ...[
              const SizedBox(height: 10),
              _bdRow('🏨  Hotels', bd['hotel_lkr']),
              _bdRow('🍽️  Food', bd['food_lkr']),
              _bdRow('🎭  Activities', bd['activities_lkr']),
              _bdRow('🚌  Transport', bd['transport_lkr']),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bdRow(String label, dynamic value) {
    final amt = (value as num?)?.toDouble() ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style:
                  const TextStyle(color: Color(0xFFCCCCCC), fontSize: 12)),
          Text('LKR ${_fmt(amt)}',
              style: const TextStyle(
                  color: Color(0xFFFDFFFC),
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  // ── Feedback ──────────────────────────────────────────────────────────────

  Widget _buildFeedback(String text) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF40C9A2).withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border:
            Border.all(color: const Color(0xFF40C9A2).withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lightbulb_outline,
              color: Color(0xFF40C9A2), size: 13),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    color: Color(0xFFCCCCCC), fontSize: 12, height: 1.4)),
          ),
        ],
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  String _fmt(double v) => v
      .toStringAsFixed(0)
      .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
}

// ── Map pin data ──────────────────────────────────────────────────────────────

class _MapPin {
  final LatLng point;
  final _PinType type;
  final Map<String, dynamic> data;
  const _MapPin({required this.point, required this.type, required this.data});
}

enum _PinType { hotel, morning, afternoon }

// ── Interactive day map ───────────────────────────────────────────────────────

class _DayMapView extends StatefulWidget {
  final Map<String, dynamic> day;
  const _DayMapView({super.key, required this.day});

  @override
  State<_DayMapView> createState() => _DayMapViewState();
}

class _DayMapViewState extends State<_DayMapView> {
  final _mapController = MapController();
  String? _selectedName;
  Map<String, dynamic>? _selectedData;
  _PinType? _selectedType;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  List<_MapPin> _buildPins() {
    final day = widget.day;
    final hotel = day['hotel'] as Map<String, dynamic>?;
    final morning = day['morning'] as List? ?? [];
    final afternoon = day['afternoon'] as List? ?? [];
    final pins = <_MapPin>[];
    if (hotel != null) {
      final lat = (hotel['lat'] as num?)?.toDouble();
      final lng = (hotel['lng'] as num?)?.toDouble();
      if (lat != null && lng != null) {
        pins.add(_MapPin(point: LatLng(lat, lng), type: _PinType.hotel, data: hotel));
      }
    }
    for (final a in morning) {
      final att = a as Map<String, dynamic>;
      final lat = (att['lat'] as num?)?.toDouble();
      final lng = (att['lng'] as num?)?.toDouble();
      if (lat != null && lng != null) {
        pins.add(_MapPin(point: LatLng(lat, lng), type: _PinType.morning, data: att));
      }
    }
    for (final a in afternoon) {
      final att = a as Map<String, dynamic>;
      final lat = (att['lat'] as num?)?.toDouble();
      final lng = (att['lng'] as num?)?.toDouble();
      if (lat != null && lng != null) {
        pins.add(_MapPin(point: LatLng(lat, lng), type: _PinType.afternoon, data: att));
      }
    }
    return pins;
  }

  void _onPinTap(_MapPin pin) {
    setState(() {
      if (_selectedName == pin.data['name']) {
        _clearPin();
      } else {
        _selectedName = pin.data['name'] as String?;
        _selectedData = pin.data;
        _selectedType = pin.type;
      }
    });
  }

  void _clearPin() {
    _selectedName = null;
    _selectedData = null;
    _selectedType = null;
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    final baseLat = (day['base_lat'] as num?)?.toDouble();
    final baseLng = (day['base_lng'] as num?)?.toDouble();
    if (baseLat == null || baseLng == null) return const SizedBox.shrink();

    final pins = _buildPins();
    if (pins.isEmpty) return const SizedBox.shrink();

    final allPoints = [LatLng(baseLat, baseLng), ...pins.map((p) => p.point)];
    final lats = allPoints.map((p) => p.latitude);
    final lngs = allPoints.map((p) => p.longitude);
    const pad = 0.018;
    final bounds = LatLngBounds(
      LatLng(lats.reduce(min) - pad, lngs.reduce(min) - pad),
      LatLng(lats.reduce(max) + pad, lngs.reduce(max) + pad),
    );
    final title = day['base'] as String? ?? 'Day Map';

    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.25)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // Header bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            color: const Color(0xFF0E1320),
            child: Row(
              children: [
                const Icon(Icons.map_outlined, color: Color(0xFF33A1FD), size: 13),
                const SizedBox(width: 6),
                const Text('Day Map',
                    style: TextStyle(color: Color(0xFFCCCCCC), fontSize: 11, fontWeight: FontWeight.w600)),
                const Spacer(),
                _legendDot(const Color(0xFF40C9A2), 'Hotel'),
                const SizedBox(width: 8),
                _legendDot(const Color(0xFF2176FF), 'Morning'),
                const SizedBox(width: 8),
                _legendDot(const Color(0xFFFF6B35), 'Afternoon'),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => _FullscreenMapPage(
                          title: title, pins: pins, bounds: bounds),
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2176FF).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.4)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.open_in_full, color: Color(0xFF33A1FD), size: 10),
                        SizedBox(width: 3),
                        Text('Full map',
                            style: TextStyle(color: Color(0xFF33A1FD), fontSize: 9, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Embedded map (pinch-zoom + buttons; no single-finger pan to avoid scroll conflict)
          SizedBox(
            height: 230,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCameraFit: CameraFit.bounds(
                        bounds: bounds, padding: const EdgeInsets.all(40)),
                    interactionOptions: const InteractionOptions(
                      flags: InteractiveFlag.pinchZoom |
                          InteractiveFlag.pinchMove |
                          InteractiveFlag.doubleTapZoom,
                    ),
                    onTap: (pos, pt) => setState(_clearPin),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
                      subdomains: const ['a', 'b', 'c'],
                      userAgentPackageName: 'com.travellanka.app',
                    ),
                    if (pins.length > 1)
                      PolylineLayer(polylines: [
                        Polyline(
                            points: pins.map((p) => p.point).toList(),
                            color: const Color(0xFF2176FF),
                            strokeWidth: 2.5),
                      ]),
                    MarkerLayer(
                      markers: pins
                          .map((pin) => Marker(
                                point: pin.point,
                                width: pin.type == _PinType.hotel ? 42 : 34,
                                height: pin.type == _PinType.hotel ? 42 : 34,
                                child: GestureDetector(
                                  onTap: () => _onPinTap(pin),
                                  child: mapPinMarker(pin, _selectedName),
                                ),
                              ))
                          .toList(),
                    ),
                  ],
                ),
                // +/− zoom controls (bottom-right)
                Positioned(
                  right: 8,
                  bottom: _selectedData != null ? 76 : 8,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _zoomBtn(Icons.add, () => _mapController.move(
                          _mapController.camera.center,
                          _mapController.camera.zoom + 1)),
                      const SizedBox(height: 3),
                      _zoomBtn(Icons.remove, () => _mapController.move(
                          _mapController.camera.center,
                          _mapController.camera.zoom - 1)),
                    ],
                  ),
                ),
                // Tap-to-see info card
                if (_selectedData != null)
                  Positioned(
                    bottom: 0, left: 0, right: 0,
                    child: mapInfoCard(_selectedData!, _selectedType!,
                        () => setState(_clearPin)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 3),
          Text(label, style: const TextStyle(color: Color(0xFF888888), fontSize: 9)),
        ],
      );

  Widget _zoomBtn(IconData icon, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
          ),
          child: Icon(icon, size: 20, color: const Color(0xFF333333)),
        ),
      );
}

// ── Shared map helpers (used by both embedded and fullscreen) ─────────────────

Widget mapPinMarker(_MapPin pin, String? selectedName) {
  final isSelected = selectedName == pin.data['name'];
  final Color color;
  final IconData icon;

  if (pin.type == _PinType.hotel) {
    color = const Color(0xFF40C9A2);
    icon = Icons.hotel;
  } else {
    color = pin.type == _PinType.morning
        ? const Color(0xFF2176FF)
        : const Color(0xFFFF6B35);
    final cat = (pin.data['category'] as String? ?? '').toLowerCase();
    icon = _ItineraryCardState._catIcons[cat] ?? Icons.place;
  }

  return AnimatedContainer(
    duration: const Duration(milliseconds: 150),
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: isSelected ? 2.5 : 1.5),
      boxShadow: [
        BoxShadow(
          color: color.withValues(alpha: isSelected ? 0.75 : 0.4),
          blurRadius: isSelected ? 12 : 5,
          spreadRadius: isSelected ? 2 : 0,
        ),
      ],
    ),
    child: Icon(icon, color: Colors.white,
        size: pin.type == _PinType.hotel ? 20 : 15),
  );
}

Widget mapInfoCard(
    Map<String, dynamic> data, _PinType type, VoidCallback onClose) {
  final name = data['name'] as String? ?? '';
  final rating = (data['rating'] as num?)?.toDouble();
  final price = (data['price_per_night_lkr'] as num?)?.toDouble();
  final category = data['category'] as String?;
  final isHotel = type == _PinType.hotel;

  final accentColor = isHotel
      ? const Color(0xFF40C9A2)
      : type == _PinType.morning
          ? const Color(0xFF2176FF)
          : const Color(0xFFFF6B35);
  final cat = (category ?? '').toLowerCase();
  final icon = isHotel
      ? Icons.hotel
      : (_ItineraryCardState._catIcons[cat] ?? Icons.place);

  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: const Color(0xFF0E1320).withValues(alpha: 0.97),
      border: Border(top: BorderSide(color: accentColor.withValues(alpha: 0.6), width: 2)),
      boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, -2))],
    ),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: accentColor.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: accentColor, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(name,
                  style: const TextStyle(
                      color: Color(0xFFFDFFFC),
                      fontSize: 13,
                      fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 3),
              if (isHotel && price != null)
                Text('LKR ${price.toStringAsFixed(0)}/night',
                    style: TextStyle(
                        color: accentColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w600))
              else if (category != null)
                Text(category,
                    style: const TextStyle(color: Color(0xFF888888), fontSize: 11)),
            ],
          ),
        ),
        if (rating != null) ...[
          const Icon(Icons.star_rounded, color: Color(0xFFFFD700), size: 14),
          const SizedBox(width: 3),
          Text(rating.toStringAsFixed(1),
              style: const TextStyle(
                  color: Color(0xFFE6E6E6),
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
          const SizedBox(width: 10),
        ],
        GestureDetector(
          onTap: onClose,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFF888888).withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.close, color: Color(0xFF888888), size: 16),
          ),
        ),
      ],
    ),
  );
}

// ── Full-screen map page ──────────────────────────────────────────────────────

class _FullscreenMapPage extends StatefulWidget {
  final String title;
  final List<_MapPin> pins;
  final LatLngBounds bounds;
  const _FullscreenMapPage(
      {required this.title, required this.pins, required this.bounds});

  @override
  State<_FullscreenMapPage> createState() => _FullscreenMapPageState();
}

class _FullscreenMapPageState extends State<_FullscreenMapPage> {
  final _mapController = MapController();
  String? _selectedName;
  Map<String, dynamic>? _selectedData;
  _PinType? _selectedType;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _onPinTap(_MapPin pin) {
    setState(() {
      if (_selectedName == pin.data['name']) {
        _clearPin();
      } else {
        _selectedName = pin.data['name'] as String?;
        _selectedData = pin.data;
        _selectedType = pin.type;
      }
    });
  }

  void _clearPin() {
    _selectedName = null;
    _selectedData = null;
    _selectedType = null;
  }

  void _resetCamera() => _mapController.fitCamera(CameraFit.bounds(
      bounds: widget.bounds,
      padding: const EdgeInsets.fromLTRB(40, 40, 40, 140)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1320),
      appBar: AppBar(
        backgroundColor: const Color(0xFF141115),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Color(0xFF33A1FD), size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(widget.title,
            style: const TextStyle(
                color: Color(0xFFFDFFFC),
                fontSize: 14,
                fontWeight: FontWeight.w700)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
              height: 1,
              color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
        ),
        actions: [
          _legendDot(const Color(0xFF40C9A2), 'Hotel'),
          const SizedBox(width: 8),
          _legendDot(const Color(0xFF2176FF), 'Morning'),
          const SizedBox(width: 8),
          _legendDot(const Color(0xFFFF6B35), 'Afternoon'),
          const SizedBox(width: 14),
        ],
      ),
      body: Stack(
        children: [
          // Full-screen map — all gestures enabled
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCameraFit: CameraFit.bounds(
                  bounds: widget.bounds,
                  padding: const EdgeInsets.fromLTRB(40, 40, 40, 140)),
              onTap: (pos, pt) => setState(_clearPin),
            ),
            children: [
              TileLayer(
                urlTemplate:
                    'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
                subdomains: const ['a', 'b', 'c'],
                userAgentPackageName: 'com.travellanka.app',
              ),
              if (widget.pins.length > 1)
                PolylineLayer(polylines: [
                  Polyline(
                      points: widget.pins.map((p) => p.point).toList(),
                      color: const Color(0xFF2176FF),
                      strokeWidth: 3),
                ]),
              MarkerLayer(
                markers: widget.pins
                    .map((pin) => Marker(
                          point: pin.point,
                          width: pin.type == _PinType.hotel ? 48 : 38,
                          height: pin.type == _PinType.hotel ? 48 : 38,
                          child: GestureDetector(
                            onTap: () => _onPinTap(pin),
                            child: mapPinMarker(pin, _selectedName),
                          ),
                        ))
                    .toList(),
              ),
            ],
          ),

          // Zoom + fit controls (bottom-right)
          Positioned(
            right: 14,
            bottom: _selectedData != null ? 110 : 30,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _controlBtn(Icons.fit_screen, _resetCamera),
                const SizedBox(height: 6),
                _controlBtn(Icons.add, () => _mapController.move(
                    _mapController.camera.center,
                    _mapController.camera.zoom + 1)),
                const SizedBox(height: 6),
                _controlBtn(Icons.remove, () => _mapController.move(
                    _mapController.camera.center,
                    _mapController.camera.zoom - 1)),
              ],
            ),
          ),

          // Info card when a pin is tapped
          if (_selectedData != null)
            Positioned(
              bottom: 0, left: 0, right: 0,
              child: mapInfoCard(
                  _selectedData!, _selectedType!, () => setState(_clearPin)),
            ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 3),
          Text(label,
              style: const TextStyle(color: Color(0xFF888888), fontSize: 9)),
        ],
      );

  Widget _controlBtn(IconData icon, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: const [
              BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2))
            ],
          ),
          child: Icon(icon, size: 22, color: const Color(0xFF333333)),
        ),
      );
}
