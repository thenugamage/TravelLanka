import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';

class WeatherScreen extends StatefulWidget {
  const WeatherScreen({super.key});

  @override
  State<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends State<WeatherScreen> {
  List<Map<String, dynamic>> _destinations = [];
  bool _loadingDests = true;
  Map<String, dynamic>? _selectedDest;

  Map<String, dynamic>? _weather;
  bool _isFetching = false;
  bool _isDetectingGps = false;
  String? _error;
  String? _displayLocation;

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

  Future<void> _fetchWeatherForDest() async {
    final dest = _selectedDest;
    if (dest == null) return;
    final lat = (dest['lat'] as num).toDouble();
    final lng = (dest['lng'] as num).toDouble();
    await _fetchWeather(lat, lng, dest['name'] as String? ?? '');
  }

  Future<void> _fetchWeatherGps() async {
    setState(() { _isDetectingGps = true; _error = null; });
    final loc = await LocationService.instance.getCurrentLocation();
    if (!mounted) return;
    setState(() => _isDetectingGps = false);
    if (!loc.hasLocation) {
      setState(() => _error = loc.error ?? 'Could not get GPS location.');
      return;
    }
    await _fetchWeather(
      loc.position!.latitude,
      loc.position!.longitude,
      loc.displayName,
    );
  }

  Future<void> _fetchWeather(double lat, double lng, String label) async {
    setState(() { _isFetching = true; _error = null; _weather = null; _displayLocation = label; });
    try {
      final data = await ApiService.getWeather(lat: lat, lng: lng);
      if (mounted) setState(() { _weather = data; _isFetching = false; });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _isFetching = false; });
    } catch (_) {
      if (mounted) setState(() { _error = 'Could not fetch weather. Check server.'; _isFetching = false; });
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1320),
      appBar: _buildAppBar(),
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
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF33A1FD)))
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLocationPanel(),
                  const SizedBox(height: 16),
                  if (_isFetching || _isDetectingGps)
                    _buildLoading()
                  else if (_error != null)
                    _buildErrorCard()
                  else if (_weather != null)
                    _buildWeatherDisplay(),
                ],
              ),
            ),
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
              color: const Color(0xFF33A1FD).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.wb_sunny_outlined, color: Color(0xFF33A1FD), size: 14),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppLocalizations.of(context).weatherLabel, style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 15, fontWeight: FontWeight.w700)),
              const Text('Live conditions for any destination', style: TextStyle(color: Color(0xFF888888), fontSize: 10)),
            ],
          ),
        ],
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
      ),
    );
  }

  // ── Location panel ────────────────────────────────────────────────────────

  Widget _buildLocationPanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2035),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('DESTINATION', style: TextStyle(color: Color(0xFF888888), fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0E1320),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.35)),
                  ),
                  child: DropdownButton<Map<String, dynamic>>(
                    value: _selectedDest,
                    isExpanded: true,
                    dropdownColor: const Color(0xFF1A2035),
                    underline: const SizedBox.shrink(),
                    icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFF33A1FD), size: 20),
                    style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 14),
                    items: _destinations.map((d) => DropdownMenuItem(
                      value: d,
                      child: Text(d['name'] as String? ?? '—', overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 14)),
                    )).toList(),
                    onChanged: (d) => setState(() {
                      _selectedDest = d;
                      _weather = null;
                      _error = null;
                    }),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // GPS button
              GestureDetector(
                onTap: _isDetectingGps || _isFetching ? null : _fetchWeatherGps,
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFF40C9A2).withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF40C9A2).withValues(alpha: 0.45)),
                  ),
                  child: _isDetectingGps
                      ? const Padding(
                          padding: EdgeInsets.all(11),
                          child: CircularProgressIndicator(color: Color(0xFF40C9A2), strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location, color: Color(0xFF40C9A2), size: 18),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: _isFetching ? null : _fetchWeatherForDest,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 13),
              decoration: BoxDecoration(
                gradient: _isFetching
                    ? null
                    : const LinearGradient(colors: [Color(0xFF2176FF), Color(0xFF33A1FD)]),
                color: _isFetching ? const Color(0xFF2176FF).withValues(alpha: 0.3) : null,
                borderRadius: BorderRadius.circular(12),
                boxShadow: _isFetching
                    ? null
                    : [BoxShadow(color: const Color(0xFF2176FF).withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4))],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.cloud_download_outlined, color: Colors.white, size: 16),
                  const SizedBox(width: 8),
                  Text(
                    _isFetching ? AppLocalizations.of(context).loading : AppLocalizations.of(context).getWeather,
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Loading ───────────────────────────────────────────────────────────────

  Widget _buildLoading() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Color(0xFF33A1FD)),
            SizedBox(height: 16),
            Text('Fetching live weather data…', style: TextStyle(color: Color(0xFF888888), fontSize: 13)),
          ],
        ),
      ),
    );
  }

  // ── Error card ────────────────────────────────────────────────────────────

  Widget _buildErrorCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.redAccent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_outlined, color: Colors.redAccent, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(_error!, style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 13)),
          ),
        ],
      ),
    );
  }

  // ── Full weather display ──────────────────────────────────────────────────

  Widget _buildWeatherDisplay() {
    final loc = AppLocalizations.of(context);
    final w = _weather!;
    final temp = (w['temperature'] as num?)?.toDouble();
    final feelsLike = (w['feels_like'] as num?)?.toDouble();
    final humidity = w['humidity'] as int?;
    final condition = w['condition'] as String? ?? '';
    final description = w['description'] as String? ?? '';
    final icon = w['icon'] as String?;
    final windSpeed = (w['wind_speed'] as num?)?.toDouble();
    final city = w['city'] as String?;
    final isOutdoor = w['is_outdoor_friendly'] as bool? ?? true;

    final accent = isOutdoor ? const Color(0xFF40C9A2) : const Color(0xFF33A1FD);
    final locationLabel = city ?? _displayLocation ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Hero card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isOutdoor
                  ? [const Color(0xFF1A2E2A), const Color(0xFF0E1A20)]
                  : [const Color(0xFF1A2240), const Color(0xFF0E1320)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (locationLabel.isNotEmpty)
                          Row(
                            children: [
                              Icon(Icons.place_outlined, color: accent, size: 14),
                              const SizedBox(width: 4),
                              Text(locationLabel,
                                  style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        const SizedBox(height: 12),
                        if (temp != null)
                          Text(
                            '${temp.toStringAsFixed(0)}°C',
                            style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 56, fontWeight: FontWeight.w300, height: 1),
                          ),
                        if (feelsLike != null)
                          Text('${loc.feelsLike} ${feelsLike.toStringAsFixed(0)}°C',
                              style: const TextStyle(color: Color(0xFF888888), fontSize: 13)),
                        const SizedBox(height: 6),
                        if (condition.isNotEmpty)
                          Text(condition,
                              style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 16, fontWeight: FontWeight.w500)),
                        if (description.isNotEmpty)
                          Text(description,
                              style: const TextStyle(color: Color(0xFF666666), fontSize: 12)),
                      ],
                    ),
                  ),
                  if (icon != null)
                    Image.network(
                      'https://openweathermap.org/img/wn/$icon@2x.png',
                      width: 80,
                      height: 80,
                      errorBuilder: (_, _, _) => Icon(Icons.wb_cloudy_outlined, color: accent, size: 60),
                    )
                  else
                    Icon(isOutdoor ? Icons.wb_sunny : Icons.cloud, color: accent, size: 60),
                ],
              ),
              const SizedBox(height: 20),
              // Metric chips row
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  if (humidity != null)
                    _metricChip(Icons.water_drop_outlined, '$humidity%', loc.humidity, const Color(0xFF33A1FD)),
                  if (windSpeed != null)
                    _metricChip(Icons.air, '${windSpeed.toStringAsFixed(1)} m/s', loc.windSpeed, const Color(0xFF9B59B6)),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Outdoor recommendation card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: accent.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: accent.withValues(alpha: 0.15),
                ),
                child: Icon(
                  isOutdoor ? Icons.wb_sunny_outlined : Icons.umbrella_outlined,
                  color: accent,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isOutdoor ? loc.outdoorFriendly : loc.indoorRecommended,
                      style: TextStyle(color: accent, fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isOutdoor
                          ? 'Weather conditions are suitable for sightseeing, beach visits, and nature trails.'
                          : 'Rain or strong winds expected. Temples, museums, and indoor attractions are ideal.',
                      style: const TextStyle(color: Color(0xFF888888), fontSize: 11, height: 1.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Detailed metrics grid
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 2.2,
          children: [
            if (humidity != null)
              _detailCard(Icons.water_drop_outlined, loc.humidity, '$humidity%', const Color(0xFF33A1FD)),
            if (windSpeed != null)
              _detailCard(Icons.air, loc.windSpeed, '${windSpeed.toStringAsFixed(1)} m/s', const Color(0xFF9B59B6)),
            if (feelsLike != null)
              _detailCard(Icons.thermostat_outlined, loc.feelsLike, '${feelsLike.toStringAsFixed(0)}°C', const Color(0xFFFFB347)),
            _detailCard(
              isOutdoor ? Icons.check_circle_outline : Icons.warning_amber_outlined,
              'Conditions',
              isOutdoor ? loc.outdoorFriendly : loc.indoorRecommended,
              accent,
            ),
          ],
        ),
      ],
    );
  }

  Widget _metricChip(IconData icon, String value, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 13),
          const SizedBox(width: 5),
          Text(value, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(width: 3),
          Text(label, style: TextStyle(color: color.withValues(alpha: 0.7), fontSize: 10)),
        ],
      ),
    );
  }

  Widget _detailCard(IconData icon, String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2035),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label, style: const TextStyle(color: Color(0xFF888888), fontSize: 10, fontWeight: FontWeight.w600)),
              Text(value, style: TextStyle(color: color, fontSize: 14, fontWeight: FontWeight.w700)),
            ],
          ),
        ],
      ),
    );
  }
}
