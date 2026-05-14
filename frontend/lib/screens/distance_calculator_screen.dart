import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';

class DistanceCalculatorScreen extends StatefulWidget {
  const DistanceCalculatorScreen({super.key});

  @override
  State<DistanceCalculatorScreen> createState() =>
      _DistanceCalculatorScreenState();
}

class _DistanceCalculatorScreenState extends State<DistanceCalculatorScreen> {
  static const _bg = Color(0xFF0E1320);
  static const _card = Color(0xFF1A2035);
  static const _blue = Color(0xFF2176FF);
  static const _blueLight = Color(0xFF33A1FD);
  static const _green = Color(0xFF40C9A2);

  List<Map<String, dynamic>> _destinations = [];
  bool _loadingDests = true;

  // Each stop: either a destination map or a GPS entry
  // GPS entry shape: {name: 'My Location', lat: ..., lng: ..., _isGps: true}
  final List<Map<String, dynamic>?> _stops = [null, null];

  String _mode = 'driving';
  bool _isCalculating = false;
  String? _error;

  Map<String, dynamic>? _result; // TripDistanceResponse

  @override
  void initState() {
    super.initState();
    _loadDestinations();
  }

  Future<void> _loadDestinations() async {
    try {
      final raw = await ApiService.getDestinations();
      if (!mounted) return;
      final list = raw
          .cast<Map<String, dynamic>>()
          .where((d) => d['lat'] != null && d['lng'] != null)
          .toList();
      setState(() {
        _destinations = list;
        _loadingDests = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingDests = false);
    }
  }

  Future<void> _useGpsForStop(int index) async {
    setState(() => _error = null);
    final loc = await LocationService.instance.getCurrentLocation();
    if (!mounted) return;
    if (!loc.hasLocation) {
      setState(() => _error = loc.error ?? 'Could not get GPS location.');
      return;
    }
    final gpsStop = {
      'name': loc.displayName,
      'lat': loc.position!.latitude,
      'lng': loc.position!.longitude,
      '_isGps': true,
    };
    setState(() => _stops[index] = gpsStop);
  }

  void _addStop() {
    setState(() => _stops.add(null));
  }

  void _removeStop(int index) {
    if (_stops.length <= 2) return;
    setState(() {
      _stops.removeAt(index);
      _result = null;
    });
  }

  Future<void> _calculate() async {
    if (_stops.any((s) => s == null)) {
      setState(() => _error = 'Please select all stops before calculating.');
      return;
    }
    setState(() {
      _isCalculating = true;
      _error = null;
      _result = null;
    });
    try {
      final locations = _stops
          .map((s) => {
                'lat': (s!['lat'] as num).toDouble(),
                'lng': (s['lng'] as num).toDouble(),
                'name': s['name'] as String? ?? '',
              })
          .toList();
      final data = await ApiService.getTripDistance(locations);
      if (mounted) setState(() { _result = data; _isCalculating = false; });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _isCalculating = false; });
    } catch (_) {
      if (mounted) setState(() { _error = 'Could not calculate route. Check server.'; _isCalculating = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _bg,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          AppLocalizations.of(context).routeCalcTitle,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/other-fuctions-screen-bg.png',
              fit: BoxFit.cover,
            ),
          ),
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x66E0ECFF), Color(0x9933A1FD)],
                  stops: [0.5, 1.0],
                ),
              ),
            ),
          ),
          _loadingDests
          ? const Center(child: CircularProgressIndicator(color: _blueLight))
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildStopsSection(),
                  const SizedBox(height: 20),
                  _buildModeSelector(),
                  const SizedBox(height: 24),
                  _buildCalculateButton(),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    _buildErrorCard(),
                  ],
                  if (_isCalculating) ...[
                    const SizedBox(height: 24),
                    const Center(
                      child: CircularProgressIndicator(color: _blueLight),
                    ),
                  ],
                  if (_result != null) ...[
                    const SizedBox(height: 24),
                    _buildResults(),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStopsSection() {
    final loc = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel(loc.stops),
        const SizedBox(height: 12),
        ...List.generate(_stops.length, (i) => _buildStopRow(i)),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: _addStop,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: _blue.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _blue.withValues(alpha: 0.30), width: 1),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.add, color: _blueLight, size: 16),
                const SizedBox(width: 6),
                Text(
                  loc.addStop,
                  style: const TextStyle(
                    color: _blueLight,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStopRow(int index) {
    final stop = _stops[index];
    final isFirst = index == 0;
    final isLast = index == _stops.length - 1;
    final label = isFirst ? 'Start' : isLast ? 'End' : 'Stop ${index + 1}';
    final isGps = stop != null && stop['_isGps'] == true;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          // Stop number indicator with connector
          SizedBox(
            width: 32,
            child: Column(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isFirst
                        ? _green.withValues(alpha: 0.20)
                        : isLast
                            ? _blue.withValues(alpha: 0.20)
                            : const Color(0xFF33A1FD).withValues(alpha: 0.15),
                    border: Border.all(
                      color: isFirst
                          ? _green
                          : isLast
                              ? _blue
                              : _blueLight,
                      width: 1.5,
                    ),
                  ),
                  child: Center(
                    child: isFirst
                        ? const Icon(Icons.trip_origin, color: _green, size: 10)
                        : isLast
                            ? const Icon(Icons.place, color: _blueLight, size: 12)
                            : Text(
                                '$index',
                                style: const TextStyle(
                                    color: _blueLight,
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700),
                              ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // Stop picker
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: _card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: stop != null
                      ? _blueLight.withValues(alpha: 0.40)
                      : Colors.white.withValues(alpha: 0.10),
                ),
              ),
              child: Row(
                children: [
                  if (isGps)
                    const Padding(
                      padding: EdgeInsets.only(right: 6),
                      child: Icon(Icons.my_location, color: _green, size: 14),
                    ),
                  Expanded(
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<Map<String, dynamic>>(
                        value: isGps ? null : stop,
                        hint: Text(
                          isGps ? stop['name'] as String : 'Select $label…',
                          style: TextStyle(
                            color: isGps
                                ? _green
                                : const Color(0xFF888888),
                            fontSize: 13,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        isExpanded: true,
                        dropdownColor: _card,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                        icon: const Icon(Icons.keyboard_arrow_down,
                            color: Color(0xFF666666), size: 18),
                        items: _destinations
                            .map(
                              (d) => DropdownMenuItem<Map<String, dynamic>>(
                                value: d,
                                child: Text(
                                  d['name'] as String? ?? '',
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() {
                              _stops[index] = val;
                              _result = null;
                            });
                          }
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          // GPS button
          GestureDetector(
            onTap: () => _useGpsForStop(index),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _green.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _green.withValues(alpha: 0.35)),
              ),
              child: const Icon(Icons.gps_fixed, color: _green, size: 16),
            ),
          ),
          // Remove button (only if more than 2 stops)
          if (_stops.length > 2) ...[
            const SizedBox(width: 6),
            GestureDetector(
              onTap: () => _removeStop(index),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.30)),
                ),
                child: const Icon(Icons.close, color: Colors.redAccent, size: 16),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildModeSelector() {
    final loc = AppLocalizations.of(context);
    final modes = [
      ('driving', Icons.directions_car_outlined, loc.driving),
      ('walking', Icons.directions_walk_outlined, loc.walking),
      ('bicycling', Icons.directions_bike_outlined, loc.cycling),
      ('transit', Icons.directions_bus_outlined, loc.transit),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel(loc.transportMode),
        const SizedBox(height: 12),
        Row(
          children: modes.map((m) {
            final (value, icon, label) = m;
            final selected = _mode == value;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () => setState(() { _mode = value; _result = null; }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: selected
                          ? _blue.withValues(alpha: 0.20)
                          : _card,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? _blueLight.withValues(alpha: 0.70)
                            : Colors.white.withValues(alpha: 0.08),
                        width: selected ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          icon,
                          color: selected ? _blueLight : const Color(0xFF666666),
                          size: 20,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          label,
                          style: TextStyle(
                            color: selected ? _blueLight : const Color(0xFF888888),
                            fontSize: 10,
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildCalculateButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _isCalculating ? null : _calculate,
        style: ElevatedButton.styleFrom(
          backgroundColor: _blue,
          disabledBackgroundColor: _blue.withValues(alpha: 0.40),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          elevation: 0,
        ),
        child: _isCalculating
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.route, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    AppLocalizations.of(context).calculateRouteBtn,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildErrorCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.withValues(alpha: 0.30)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.redAccent, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _error!,
              style: const TextStyle(color: Colors.redAccent, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResults() {
    final loc = AppLocalizations.of(context);
    final totalKm = (_result!['total_distance_km'] as num?)?.toDouble() ?? 0.0;
    final totalMins = (_result!['total_duration_minutes'] as num?)?.toDouble() ?? 0.0;
    final legs = (_result!['legs'] as List?)?.cast<Map<String, dynamic>>() ?? [];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel(loc.routeSummary),
        const SizedBox(height: 12),
        // Total summary card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: _blue.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _blue.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Expanded(
                child: _statColumn(
                  Icons.straighten,
                  _formatKm(totalKm),
                  loc.totalDistance,
                  _blueLight,
                ),
              ),
              Container(
                width: 1,
                height: 48,
                color: Colors.white.withValues(alpha: 0.10),
              ),
              Expanded(
                child: _statColumn(
                  Icons.access_time_outlined,
                  _formatMins(totalMins),
                  loc.totalDuration,
                  _green,
                ),
              ),
              Container(
                width: 1,
                height: 48,
                color: Colors.white.withValues(alpha: 0.10),
              ),
              Expanded(
                child: _statColumn(
                  _modeIcon(_mode),
                  _stops.length.toString(),
                  loc.stops,
                  const Color(0xFFFFBE0B),
                ),
              ),
            ],
          ),
        ),
        if (legs.isNotEmpty) ...[
          const SizedBox(height: 20),
          _sectionLabel(loc.legBreakdown),
          const SizedBox(height: 12),
          ...legs.asMap().entries.map((e) => _buildLegCard(e.key, e.value)),
        ],
      ],
    );
  }

  Widget _statColumn(IconData icon, String value, String label, Color color) {
    return Column(
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF888888),
            fontSize: 10,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildLegCard(int index, Map<String, dynamic> leg) {
    final fromName = leg['from_name'] as String? ?? 'Stop ${index + 1}';
    final toName = leg['to_name'] as String? ?? 'Stop ${index + 2}';
    final distText = leg['distance_text'] as String?;
    final durText = leg['duration_text'] as String?;
    final km = (leg['distance_km'] as num?)?.toDouble();
    final mins = (leg['duration_minutes'] as num?)?.toDouble();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // From → To
            Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _green.withValues(alpha: 0.15),
                    border: Border.all(color: _green.withValues(alpha: 0.50)),
                  ),
                  child: Center(
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                          color: _green,
                          fontSize: 9,
                          fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    fromName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Container(
                width: 1,
                height: 10,
                color: Colors.white.withValues(alpha: 0.15),
                margin: const EdgeInsets.symmetric(vertical: 2),
              ),
            ),
            Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _blue.withValues(alpha: 0.15),
                    border: Border.all(color: _blue.withValues(alpha: 0.50)),
                  ),
                  child: Center(
                    child: Text(
                      '${index + 2}',
                      style: const TextStyle(
                          color: _blueLight,
                          fontSize: 9,
                          fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    toName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Distance + duration chips
            Row(
              children: [
                _legChip(
                  Icons.straighten,
                  distText ?? (km != null ? _formatKm(km) : '—'),
                  _blueLight,
                ),
                const SizedBox(width: 8),
                _legChip(
                  Icons.access_time_outlined,
                  durText ?? (mins != null ? _formatMins(mins) : '—'),
                  _green,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _legChip(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 12),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        color: Color(0xFF888888),
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.2,
      ),
    );
  }

  String _formatKm(double km) {
    if (km < 1) return '${(km * 1000).round()} m';
    return '${km.toStringAsFixed(1)} km';
  }

  String _formatMins(double mins) {
    if (mins < 60) return '${mins.round()} min';
    final h = (mins / 60).floor();
    final m = (mins % 60).round();
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  IconData _modeIcon(String mode) {
    return switch (mode) {
      'walking' => Icons.directions_walk_outlined,
      'bicycling' => Icons.directions_bike_outlined,
      'transit' => Icons.directions_bus_outlined,
      _ => Icons.directions_car_outlined,
    };
  }
}
