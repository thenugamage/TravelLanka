import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../l10n/app_localizations.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';

class SmartPlannerScreen extends StatefulWidget {
  const SmartPlannerScreen({super.key});

  @override
  State<SmartPlannerScreen> createState() => _SmartPlannerScreenState();
}

class _SmartPlannerScreenState extends State<SmartPlannerScreen> {
  // ── Destinations (for picker) ─────────────────────────────────────────────
  List<Map<String, dynamic>> _destinations = [];
  bool _loadingDests = true;
  Map<String, dynamic>? _selectedDest;

  // ── GPS mode ──────────────────────────────────────────────────────────────
  bool _useGps = false;

  // ── Plan state ────────────────────────────────────────────────────────────
  double _maxTravelHours = 3.0;
  Map<String, dynamic>? _plan;
  Map<String, dynamic>? _route;
  bool _isPlanning = false;
  bool _isCalcRoute = false;
  String? _planError;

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
        if (list.isNotEmpty) _selectedDest = list.first;
        _loadingDests = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingDests = false);
    }
  }

  Future<void> _buildPlan() async {
    double lat;
    double lng;

    if (_useGps) {
      final locState = await LocationService.instance.getCurrentLocation();
      if (!mounted) return;
      if (!locState.hasLocation) {
        setState(() {
          _planError = locState.error ?? 'Could not get GPS location.';
        });
        return;
      }
      lat = locState.position!.latitude;
      lng = locState.position!.longitude;
    } else {
      final dest = _selectedDest;
      if (dest == null) return;
      lat = (dest['lat'] as num).toDouble();
      lng = (dest['lng'] as num).toDouble();
    }

    setState(() {
      _isPlanning = true;
      _planError = null;
      _plan = null;
      _route = null;
    });

    try {
      final data = await ApiService.getSmartDayPlan(
        lat: lat,
        lng: lng,
        maxTravelHours: _maxTravelHours,
      );
      if (mounted) setState(() { _plan = data; _isPlanning = false; });
    } on ApiException catch (e) {
      if (mounted) setState(() { _planError = e.message; _isPlanning = false; });
    } catch (_) {
      if (mounted) setState(() { _planError = 'Could not build plan. Check server.'; _isPlanning = false; });
    }
  }

  Future<void> _calculateRoute() async {
    if (_plan == null) return;
    final all = [
      ...(_plan!['places_to_visit'] as List? ?? []),
      ...(_plan!['recommended_restaurants'] as List? ?? []),
    ].cast<Map<String, dynamic>>();
    final locations = all
        .where((p) => p['lat'] != null && p['lng'] != null)
        .map((p) => {'name': p['name'] as String? ?? '', 'lat': p['lat'], 'lng': p['lng']})
        .toList();
    if (locations.length < 2) return;
    setState(() => _isCalcRoute = true);
    try {
      final r = await ApiService.getTripDistance(locations);
      if (mounted) setState(() { _route = r; _isCalcRoute = false; });
    } catch (_) {
      if (mounted) setState(() => _isCalcRoute = false);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1320),
      appBar: _buildAppBar(),
      body: _loadingDests
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF33A1FD)))
          : _destinations.isEmpty
              ? _buildNoDests()
              : CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(child: _buildInputPanel()),
                    if (_isPlanning)
                      const SliverFillRemaining(
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(color: Color(0xFF33A1FD)),
                              SizedBox(height: 16),
                              Text('Building your smart day plan…',
                                  style: TextStyle(color: Color(0xFF888888), fontSize: 13)),
                            ],
                          ),
                        ),
                      )
                    else if (_planError != null)
                      SliverToBoxAdapter(child: _buildError())
                    else if (_plan != null)
                      SliverToBoxAdapter(child: _buildResults()),
                  ],
                ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: const Color(0xFF141115),
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF33A1FD), size: 18),
        onPressed: () => Navigator.pop(context),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [Color(0xFF2176FF), Color(0xFF33A1FD)]),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.auto_awesome, color: Colors.white, size: 14),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppLocalizations.of(context).smartDayPlanner,
                  style: const TextStyle(
                      color: Color(0xFFFDFFFC),
                      fontSize: 15,
                      fontWeight: FontWeight.w700)),
              const Text('Weather-aware · Real-time data',
                  style: TextStyle(color: Color(0xFF888888), fontSize: 10)),
            ],
          ),
        ],
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(
            height: 1,
            color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
      ),
    );
  }

  // ── Input panel ───────────────────────────────────────────────────────────

  Widget _buildInputPanel() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2035),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: const Color(0xFF2176FF).withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // GPS / Destination toggle
          Row(
            children: [
              const Text('LOCATION SOURCE',
                  style: TextStyle(
                      color: Color(0xFF888888),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8)),
              const Spacer(),
              _modeChip(
                label: 'Destination',
                icon: Icons.place_outlined,
                active: !_useGps,
                onTap: () => setState(() { _useGps = false; _plan = null; _route = null; _planError = null; }),
              ),
              const SizedBox(width: 6),
              _modeChip(
                label: 'My GPS',
                icon: Icons.my_location,
                active: _useGps,
                onTap: () => setState(() { _useGps = true; _plan = null; _route = null; _planError = null; }),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Destination picker (shown when not using GPS)
          if (!_useGps) ...[
            const Text('DESTINATION',
                style: TextStyle(
                    color: Color(0xFF888888),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF0E1320),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: const Color(0xFF2176FF).withValues(alpha: 0.35)),
              ),
              child: DropdownButton<Map<String, dynamic>>(
                value: _selectedDest,
                isExpanded: true,
                dropdownColor: const Color(0xFF1A2035),
                underline: const SizedBox.shrink(),
                icon: const Icon(Icons.keyboard_arrow_down,
                    color: Color(0xFF33A1FD), size: 20),
                style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 14),
                items: _destinations
                    .map((d) => DropdownMenuItem(
                          value: d,
                          child: Text(
                            d['name'] as String? ?? '—',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Color(0xFFFDFFFC), fontSize: 14),
                          ),
                        ))
                    .toList(),
                onChanged: (d) => setState(() {
                  _selectedDest = d;
                  _plan = null;
                  _route = null;
                  _planError = null;
                }),
              ),
            ),
          ] else ...[
            // GPS status display
            ListenableBuilder(
              listenable: LocationService.instance,
              builder: (_, _) {
                final loc = LocationService.instance.state;
                final hasLoc = loc.hasLocation;
                final isReq = loc.status == LocationStatus.requesting;
                final accent = hasLoc ? const Color(0xFF40C9A2) : const Color(0xFF33A1FD);
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.07),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: accent.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      isReq
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  color: accent, strokeWidth: 2),
                            )
                          : Icon(
                              hasLoc ? Icons.my_location : Icons.location_searching,
                              color: accent,
                              size: 16),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isReq
                              ? 'Getting your location…'
                              : hasLoc
                                  ? loc.displayName
                                  : loc.error ?? 'Tap "Build My Day Plan" to detect location',
                          style: TextStyle(
                              color: hasLoc ? const Color(0xFFFDFFFC) : const Color(0xFF888888),
                              fontSize: 12),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],

          const SizedBox(height: 18),

          // Travel hours slider
          Row(
            children: [
              const Text('MAX TRAVEL TIME',
                  style: TextStyle(
                      color: Color(0xFF888888),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFF2176FF).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${_maxTravelHours.toStringAsFixed(1)} h',
                  style: const TextStyle(
                      color: Color(0xFF33A1FD),
                      fontSize: 13,
                      fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: const Color(0xFF2176FF),
              inactiveTrackColor:
                  const Color(0xFF2176FF).withValues(alpha: 0.15),
              thumbColor: const Color(0xFF33A1FD),
              overlayColor:
                  const Color(0xFF2176FF).withValues(alpha: 0.15),
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
            ),
            child: Slider(
              value: _maxTravelHours,
              min: 0.5,
              max: 8.0,
              divisions: 15,
              onChanged: (v) => setState(() => _maxTravelHours = v),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text('0.5 h', style: TextStyle(color: Color(0xFF555555), fontSize: 10)),
              Text('8 h', style: TextStyle(color: Color(0xFF555555), fontSize: 10)),
            ],
          ),

          const SizedBox(height: 18),

          // Build button
          GestureDetector(
            onTap: _isPlanning ? null : _buildPlan,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                gradient: _isPlanning
                    ? null
                    : const LinearGradient(
                        colors: [Color(0xFF2176FF), Color(0xFF33A1FD)]),
                color: _isPlanning
                    ? const Color(0xFF2176FF).withValues(alpha: 0.3)
                    : null,
                borderRadius: BorderRadius.circular(12),
                boxShadow: _isPlanning
                    ? null
                    : [
                        BoxShadow(
                          color: const Color(0xFF2176FF).withValues(alpha: 0.35),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.auto_awesome, color: Colors.white, size: 16),
                  const SizedBox(width: 8),
                  Text(
                    _isPlanning ? 'Building plan…' : 'Build My Day Plan',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Results ───────────────────────────────────────────────────────────────

  Widget _buildResults() {
    final plan = _plan!;
    final weather = plan['weather'] as Map<String, dynamic>?;
    final explanation = plan['weather_explanation'] as String? ?? '';
    final places = (plan['places_to_visit'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    final restaurants = (plan['recommended_restaurants'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    final totalPlaces = plan['total_places'] as int? ?? places.length + restaurants.length;
    final travelMin = (plan['travel_time_minutes'] as num?)?.toDouble();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Weather banner
          if (weather != null) _buildWeatherBanner(weather),

          const SizedBox(height: 14),

          // Stats row
          Row(
            children: [
              _statChip(Icons.place_outlined, '$totalPlaces places',
                  const Color(0xFF2176FF)),
              const SizedBox(width: 8),
              if (travelMin != null)
                _statChip(
                    Icons.schedule_outlined,
                    '~${(travelMin / 60).toStringAsFixed(1)} h travel',
                    const Color(0xFF40C9A2)),
            ],
          ),

          // Weather explanation
          if (explanation.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF2176FF).withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: const Color(0xFF2176FF).withValues(alpha: 0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline,
                      color: Color(0xFF33A1FD), size: 15),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(explanation,
                          style: const TextStyle(
                              color: Color(0xFFCCCCCC),
                              fontSize: 12,
                              height: 1.5))),
                ],
              ),
            ),
          ],

          // Places to visit
          if (places.isNotEmpty) ...[
            const SizedBox(height: 20),
            _sectionLabel('PLACES TO VISIT'),
            const SizedBox(height: 10),
            ...places.asMap().entries.map((e) =>
                _placeTile(e.key + 1, e.value, const Color(0xFF40C9A2))),
          ],

          // Restaurants
          if (restaurants.isNotEmpty) ...[
            const SizedBox(height: 20),
            _sectionLabel('FOOD & RESTAURANTS'),
            const SizedBox(height: 10),
            ...restaurants.asMap().entries.map((e) =>
                _placeTile(e.key + 1, e.value, const Color(0xFFFF8C00))),
          ],

          // Route result
          if (_route != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF40C9A2).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: const Color(0xFF40C9A2).withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.route_outlined,
                      color: Color(0xFF40C9A2), size: 20),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          'Total route: ${_route!['total_distance_km']} km',
                          style: const TextStyle(
                              color: Color(0xFF40C9A2),
                              fontSize: 13,
                              fontWeight: FontWeight.w600)),
                      Text(
                          '~${_route!['total_duration_minutes']} min driving',
                          style: const TextStyle(
                              color: Color(0xFF888888), fontSize: 11)),
                    ],
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),

          // Calculate route button
          if (places.length + restaurants.length >= 2)
            GestureDetector(
              onTap: _isCalcRoute ? null : _calculateRoute,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 13),
                decoration: BoxDecoration(
                  color: const Color(0xFF33A1FD).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: const Color(0xFF33A1FD).withValues(alpha: 0.45)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_isCalcRoute)
                      const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              color: Color(0xFF33A1FD), strokeWidth: 2))
                    else
                      const Icon(Icons.route_outlined,
                          color: Color(0xFF33A1FD), size: 16),
                    const SizedBox(width: 8),
                    Text(
                      _isCalcRoute ? 'Calculating…' : 'Calculate Full Route',
                      style: const TextStyle(
                          color: Color(0xFF33A1FD),
                          fontSize: 13,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── Weather banner ─────────────────────────────────────────────────────────

  Widget _buildWeatherBanner(Map<String, dynamic> w) {
    final temp = (w['temperature'] as num?)?.toDouble();
    final condition = w['condition'] as String? ?? '';
    final description = w['description'] as String? ?? '';
    final isOutdoor = w['is_outdoor_friendly'] as bool? ?? true;
    final icon = w['icon'] as String?;
    final accent =
        isOutdoor ? const Color(0xFF40C9A2) : const Color(0xFF33A1FD);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          if (icon != null)
            Image.network(
              'https://openweathermap.org/img/wn/$icon@2x.png',
              width: 40,
              height: 40,
              errorBuilder: (_, _, _) =>
                  Icon(Icons.wb_cloudy_outlined, color: accent, size: 30),
            )
          else
            Icon(
                isOutdoor
                    ? Icons.wb_sunny_outlined
                    : Icons.cloud_outlined,
                color: accent,
                size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (temp != null)
                      Text('${temp.toStringAsFixed(0)}°C',
                          style: const TextStyle(
                              color: Color(0xFFFDFFFC),
                              fontSize: 16,
                              fontWeight: FontWeight.w700)),
                    if (temp != null) const SizedBox(width: 8),
                    Text(condition,
                        style: const TextStyle(
                            color: Color(0xFFCCCCCC), fontSize: 13)),
                  ],
                ),
                if (description.isNotEmpty)
                  Text(description,
                      style: const TextStyle(
                          color: Color(0xFF888888), fontSize: 11)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                    isOutdoor
                        ? Icons.wb_sunny_outlined
                        : Icons.umbrella_outlined,
                    color: accent,
                    size: 12),
                const SizedBox(width: 4),
                Text(
                  isOutdoor ? 'Good day' : 'Indoor rec.',
                  style: TextStyle(
                      color: accent,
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

  // ── Place tile ─────────────────────────────────────────────────────────────

  Widget _placeTile(int index, Map<String, dynamic> place, Color accent) {
    final name = place['name'] as String? ?? '—';
    final vicinity = place['vicinity'] as String?;
    final rating = (place['rating'] as num?)?.toDouble();
    final photoUrl = place['photo_url'] as String?;
    final openNow = place['open_now'] as bool?;
    final types = (place['types'] as List? ?? []).cast<String>();
    final category = types.isNotEmpty
        ? types.first.replaceAll('_', ' ')
        : place['category'] as String? ?? '';
    final placeId = place['place_id'] as String?;
    final destLat = (_selectedDest?['lat'] as num?)?.toDouble() ?? 0;
    final destLng = (_selectedDest?['lng'] as num?)?.toDouble() ?? 0;

    return GestureDetector(
      onTap: placeId != null
          ? () => _openPlaceDetail(place, destLat, destLng)
          : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF1A2035),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: accent.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text('$index',
                    style: TextStyle(
                        color: accent,
                        fontSize: 13,
                        fontWeight: FontWeight.w700)),
              ),
            ),
            const SizedBox(width: 10),
            if (photoUrl != null && photoUrl.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  photoUrl,
                  width: 52,
                  height: 52,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Color(0xFFFDFFFC),
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                  if (vicinity != null)
                    Text(vicinity,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Color(0xFF888888), fontSize: 11)),
                  if (category.isNotEmpty)
                    Text(category,
                        style: TextStyle(
                            color: accent.withValues(alpha: 0.8),
                            fontSize: 10)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (rating != null) ...[
                  const Icon(Icons.star_rounded,
                      color: Color(0xFFFFD700), size: 13),
                  Text(rating.toStringAsFixed(1),
                      style: const TextStyle(
                          color: Color(0xFFCCCCCC), fontSize: 11)),
                ],
                if (openNow != null) ...[
                  const SizedBox(height: 3),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: openNow
                          ? const Color(0xFF40C9A2).withValues(alpha: 0.15)
                          : Colors.redAccent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      openNow ? 'Open' : 'Closed',
                      style: TextStyle(
                          color:
                              openNow ? const Color(0xFF40C9A2) : Colors.redAccent,
                          fontSize: 10,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
                if (placeId != null) ...[
                  const SizedBox(height: 4),
                  const Icon(Icons.chevron_right,
                      color: Color(0xFF555555), size: 16),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openPlaceDetail(
      Map<String, dynamic> place, double originLat, double originLng) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PlaceDetailSheetLocal(
        place: place,
        originLat: originLat,
        originLng: originLng,
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  Widget _modeChip({
    required String label,
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    const accent = Color(0xFF2176FF);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active
              ? accent.withValues(alpha: 0.18)
              : const Color(0xFF0E1320),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active
                ? accent.withValues(alpha: 0.6)
                : const Color(0xFF333333),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                color: active ? const Color(0xFF33A1FD) : const Color(0xFF555555),
                size: 13),
            const SizedBox(width: 5),
            Text(label,
                style: TextStyle(
                    color: active
                        ? const Color(0xFF33A1FD)
                        : const Color(0xFF666666),
                    fontSize: 11,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  Widget _statChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 13),
          const SizedBox(width: 5),
          Text(label,
              style: TextStyle(
                  color: color, fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined,
              color: Color(0xFF555555), size: 48),
          const SizedBox(height: 16),
          Text(_planError!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 13)),
          const SizedBox(height: 20),
          GestureDetector(
            onTap: _buildPlan,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF2176FF).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: const Color(0xFF2176FF).withValues(alpha: 0.5)),
              ),
              child: const Text('Try Again',
                  style: TextStyle(color: Color(0xFF33A1FD), fontSize: 13)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoDests() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Text('No destinations found. Check server connection.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF888888), fontSize: 13)),
      ),
    );
  }
}

// ── Place detail sheet (local copy, same as nearby_screen) ─────────────────

class _PlaceDetailSheetLocal extends StatefulWidget {
  final Map<String, dynamic> place;
  final double originLat;
  final double originLng;

  const _PlaceDetailSheetLocal({
    required this.place,
    required this.originLat,
    required this.originLng,
  });

  @override
  State<_PlaceDetailSheetLocal> createState() =>
      _PlaceDetailSheetLocalState();
}

class _PlaceDetailSheetLocalState extends State<_PlaceDetailSheetLocal> {
  Map<String, dynamic>? _details;
  Map<String, dynamic>? _distance;
  bool _loadingDetails = true;
  bool _loadingDistance = true;

  @override
  void initState() {
    super.initState();
    final placeId = widget.place['place_id'] as String?;
    if (placeId != null) {
      _loadDetails(placeId);
    } else {
      setState(() => _loadingDetails = false);
    }
    _loadDistance();
  }

  Future<void> _loadDetails(String placeId) async {
    try {
      final d = await ApiService.getPlaceDetails(placeId);
      if (mounted) setState(() { _details = d; _loadingDetails = false; });
    } catch (_) {
      if (mounted) setState(() => _loadingDetails = false);
    }
  }

  Future<void> _loadDistance() async {
    final lat = (widget.place['lat'] as num?)?.toDouble();
    final lng = (widget.place['lng'] as num?)?.toDouble();
    if (lat == null || lng == null) {
      setState(() => _loadingDistance = false);
      return;
    }
    try {
      final d = await ApiService.getPlaceDistance(
        originLat: widget.originLat,
        originLng: widget.originLng,
        destLat: lat,
        destLng: lng,
      );
      if (mounted) setState(() { _distance = d; _loadingDistance = false; });
    } catch (_) {
      if (mounted) setState(() => _loadingDistance = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final place = widget.place;
    final name = (_details?['name'] ?? place['name']) as String? ?? '—';
    final photoUrls =
        (_details?['photo_urls'] as List?)?.cast<String>() ?? [];
    final photoUrl = photoUrls.isNotEmpty
        ? photoUrls.first
        : place['photo_url'] as String?;
    final address = _details?['formatted_address'] as String?;
    final phone = _details?['phone_number'] as String?;
    final website = _details?['website'] as String?;
    final googleUrl = _details?['google_maps_url'] as String?;
    final openNow =
        (_details?['open_now'] ?? place['open_now']) as bool?;
    final hours =
        (_details?['opening_hours'] as List?)?.cast<String>();
    final reviews =
        (_details?['reviews'] as List?)?.cast<Map<String, dynamic>>();
    final rating =
        ((_details?['rating'] ?? place['rating']) as num?)?.toDouble();
    final totalRatings = (_details?['user_ratings_total'] ??
        place['user_ratings_total']) as int?;

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (_, controller) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFF141C2E),
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            _handle(),
            if (photoUrl != null && photoUrl.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(photoUrl,
                    height: 180,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink()),
              ),
              const SizedBox(height: 14),
            ],
            Text(name,
                style: const TextStyle(
                    color: Color(0xFFFDFFFC),
                    fontSize: 18,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Row(
              children: [
                if (rating != null) ...[
                  const Icon(Icons.star_rounded,
                      color: Color(0xFFFFD700), size: 16),
                  const SizedBox(width: 4),
                  Text(rating.toStringAsFixed(1),
                      style: const TextStyle(
                          color: Color(0xFFCCCCCC),
                          fontSize: 13,
                          fontWeight: FontWeight.w600)),
                  if (totalRatings != null)
                    Text('  ($totalRatings reviews)',
                        style: const TextStyle(
                            color: Color(0xFF666666), fontSize: 12)),
                  const SizedBox(width: 12),
                ],
                if (openNow != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: openNow
                          ? const Color(0xFF40C9A2).withValues(alpha: 0.15)
                          : Colors.redAccent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      openNow ? 'Open Now' : 'Closed',
                      style: TextStyle(
                          color: openNow
                              ? const Color(0xFF40C9A2)
                              : Colors.redAccent,
                          fontSize: 11,
                          fontWeight: FontWeight.w600),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (_loadingDistance)
              const LinearProgressIndicator(
                  color: Color(0xFF2176FF),
                  backgroundColor: Color(0xFF1A2035))
            else if (_distance != null) ...[
              _infoRow(Icons.directions_car_outlined, const Color(0xFF33A1FD),
                  '${_distance!['distance_text']} · ${_distance!['duration_text']}'),
              const SizedBox(height: 4),
            ],
            if (address != null)
              _infoRow(Icons.location_on_outlined,
                  const Color(0xFF888888), address),
            if (phone != null)
              _infoRow(Icons.phone_outlined, const Color(0xFF40C9A2), phone),
            if (website != null)
              GestureDetector(
                onTap: () => _launch(website),
                child: _infoRow(Icons.language_outlined,
                    const Color(0xFF33A1FD), website,
                    isLink: true),
              ),
            if (hours != null && hours.isNotEmpty) ...[
              const SizedBox(height: 12),
              _sectionLabel('OPENING HOURS'),
              const SizedBox(height: 6),
              ...hours.map((h) => Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Text(h,
                        style: const TextStyle(
                            color: Color(0xFFCCCCCC),
                            fontSize: 12,
                            height: 1.4)),
                  )),
            ],
            if (_loadingDetails) ...[
              const SizedBox(height: 16),
              const Center(
                  child: CircularProgressIndicator(
                      color: Color(0xFF33A1FD), strokeWidth: 2)),
            ],
            if (reviews != null && reviews.isNotEmpty) ...[
              const SizedBox(height: 16),
              _sectionLabel('REVIEWS'),
              const SizedBox(height: 8),
              ...reviews.map(_buildReviewCard),
            ],
            if (googleUrl != null) ...[
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () => _launch(googleUrl),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color:
                        const Color(0xFF2176FF).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: const Color(0xFF2176FF)
                            .withValues(alpha: 0.4)),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.map_outlined,
                          color: Color(0xFF33A1FD), size: 16),
                      SizedBox(width: 8),
                      Text('Open in Google Maps',
                          style: TextStyle(
                              color: Color(0xFF33A1FD),
                              fontSize: 13,
                              fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, Color color, String text,
      {bool isLink = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 15),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: TextStyle(
                    color: isLink
                        ? const Color(0xFF33A1FD)
                        : const Color(0xFFCCCCCC),
                    fontSize: 12,
                    height: 1.4,
                    decoration:
                        isLink ? TextDecoration.underline : null)),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewCard(Map<String, dynamic> r) {
    final author = r['author_name'] as String? ?? 'Anonymous';
    final rating = (r['rating'] as num?)?.toDouble();
    final text = r['text'] as String?;
    final time = r['relative_time'] as String?;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2035),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: const Color(0xFF2176FF).withValues(alpha: 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                  child: Text(author,
                      style: const TextStyle(
                          color: Color(0xFFCCCCCC),
                          fontSize: 12,
                          fontWeight: FontWeight.w600))),
              if (rating != null) ...[
                const Icon(Icons.star_rounded,
                    color: Color(0xFFFFD700), size: 12),
                const SizedBox(width: 3),
                Text(rating.toStringAsFixed(1),
                    style: const TextStyle(
                        color: Color(0xFFCCCCCC), fontSize: 11)),
              ],
              if (time != null) ...[
                const SizedBox(width: 8),
                Text(time,
                    style: const TextStyle(
                        color: Color(0xFF666666), fontSize: 10)),
              ],
            ],
          ),
          if (text != null && text.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(text,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Color(0xFF888888),
                    fontSize: 12,
                    height: 1.4)),
          ],
        ],
      ),
    );
  }

  Future<void> _launch(String url) async {
    final uri = Uri.tryParse(url);
    if (uri != null && await canLaunchUrl(uri)) {
      launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

// ── Shared helpers ─────────────────────────────────────────────────────────────

Widget _handle() {
  return Center(
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      width: 36,
      height: 4,
      decoration: BoxDecoration(
          color: const Color(0xFF444444),
          borderRadius: BorderRadius.circular(2)),
    ),
  );
}

Widget _sectionLabel(String text) {
  return Text(
    text,
    style: const TextStyle(
      color: Color(0xFF888888),
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.8,
    ),
  );
}
