import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../l10n/app_localizations.dart';
import '../services/api_service.dart';

// ── Entry point ───────────────────────────────────────────────────────────────

class NearbyScreen extends StatefulWidget {
  final double lat;
  final double lng;
  final String locationName;

  const NearbyScreen({
    super.key,
    required this.lat,
    required this.lng,
    required this.locationName,
  });

  @override
  State<NearbyScreen> createState() => _NearbyScreenState();
}

class _NearbyScreenState extends State<NearbyScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  Map<String, dynamic>? _nearby;
  Map<String, dynamic>? _weather;
  bool _isLoading = true;
  String? _error;

  static const _tabs = [
    ('Restaurants', Icons.restaurant_outlined),
    ('Attractions', Icons.attractions_outlined),
    ('Shopping', Icons.shopping_bag_outlined),
    ('Parks', Icons.park_outlined),
    ('Services', Icons.local_hospital_outlined),
  ];

  static const _tabKeys = [
    'restaurants',
    'attractions',
    'shopping',
    'parks',
    'services',
  ];

  static const _emptyLabels = [
    'No restaurants found nearby.',
    'No attractions found nearby.',
    'No shopping venues found nearby.',
    'No parks found nearby.',
    'No services found nearby.',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      // Fetch nearby places — this is critical; failure shows error screen.
      final rawNearby = await ApiService.getNearbyPlaces(lat: widget.lat, lng: widget.lng);
      if (!mounted) return;
      rawNearby['services'] = [
        ...(rawNearby['hospitals'] as List? ?? []),
        ...(rawNearby['police'] as List? ?? []),
        ...(rawNearby['pharmacies'] as List? ?? []),
      ];

      // Fetch weather independently — failure just hides the banner.
      Map<String, dynamic>? weather;
      try {
        final w = await ApiService.getWeather(lat: widget.lat, lng: widget.lng);
        if (w['available'] == true) weather = w;
      } catch (_) {
        // weather unavailable — screen still works fine without it
      }

      if (!mounted) return;
      setState(() {
        _nearby = rawNearby;
        _weather = weather;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _isLoading = false; });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Could not load nearby places. Check server connection.';
          _isLoading = false;
        });
      }
    }
  }

  void _openSmartPlan() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SmartPlanSheet(lat: widget.lat, lng: widget.lng),
    );
  }

  void _openPlaceDetail(Map<String, dynamic> place) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PlaceDetailSheet(
        place: place,
        originLat: widget.lat,
        originLng: widget.lng,
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1320),
      appBar: _buildAppBar(),
      floatingActionButton: _isLoading
          ? null
          : FloatingActionButton.extended(
              onPressed: _openSmartPlan,
              backgroundColor: const Color(0xFF2176FF),
              elevation: 4,
              icon: const Icon(Icons.auto_awesome, color: Colors.white, size: 18),
              label: const Text(
                'Smart Plan',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
              ),
            ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF33A1FD)))
          : _error != null
              ? _buildError()
              : Column(
                  children: [
                    if (_weather != null) _buildWeatherBanner(),
                    _buildTabBar(),
                    Expanded(child: _buildTabContent()),
                  ],
                ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final loc = AppLocalizations.of(context);
    return AppBar(
      backgroundColor: const Color(0xFF141115),
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new,
            color: Color(0xFF33A1FD), size: 18),
        onPressed: () => Navigator.pop(context),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(loc.nearbyTitle,
              style: const TextStyle(
                  color: Color(0xFFFDFFFC),
                  fontSize: 15,
                  fontWeight: FontWeight.w700)),
          Text(widget.locationName,
              style:
                  const TextStyle(color: Color(0xFF888888), fontSize: 11)),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh, color: Color(0xFF33A1FD), size: 20),
          onPressed: _loadAll,
          tooltip: 'Refresh',
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(
            height: 1,
            color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
      ),
    );
  }

  Widget _buildWeatherBanner() {
    final w = _weather!;
    final temp = (w['temperature'] as num?)?.toDouble();
    final condition = w['condition'] as String? ?? '';
    final description = w['description'] as String? ?? '';
    final isOutdoor = w['is_outdoor_friendly'] as bool? ?? true;
    final icon = w['icon'] as String?;
    final accent =
        isOutdoor ? const Color(0xFF40C9A2) : const Color(0xFF33A1FD);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
              width: 38,
              height: 38,
              errorBuilder: (_, _, _) =>
                  Icon(Icons.wb_cloudy_outlined, color: accent, size: 28),
            )
          else
            Icon(
                isOutdoor
                    ? Icons.wb_sunny_outlined
                    : Icons.cloud_outlined,
                color: accent,
                size: 28),
          const SizedBox(width: 10),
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
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                  isOutdoor ? 'Outdoor' : 'Indoor',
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

  Widget _buildTabBar() {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        indicator: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFF2176FF), Color(0xFF33A1FD)]),
          borderRadius: BorderRadius.circular(20),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: Colors.white,
        unselectedLabelColor: const Color(0xFF888888),
        labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        tabs: _tabs
            .map((t) => Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(t.$2, size: 14),
                      const SizedBox(width: 5),
                      Text(t.$1),
                    ],
                  ),
                ))
            .toList(),
      ),
    );
  }

  Widget _buildTabContent() {
    if (_nearby == null) return const SizedBox.shrink();
    return TabBarView(
      controller: _tabController,
      children: List.generate(_tabKeys.length, (i) {
        final items = (_nearby![_tabKeys[i]] as List? ?? [])
            .cast<Map<String, dynamic>>();
        if (items.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.location_off_outlined,
                    color: Color(0xFF555555), size: 40),
                const SizedBox(height: 12),
                Text(_emptyLabels[i],
                    style: const TextStyle(
                        color: Color(0xFF888888), fontSize: 13)),
              ],
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
          itemCount: items.length,
          itemBuilder: (_, idx) => _buildPlaceTile(items[idx]),
        );
      }),
    );
  }

  Widget _buildPlaceTile(Map<String, dynamic> place) {
    final name = place['name'] as String? ?? '—';
    final vicinity = place['vicinity'] as String?;
    final rating = (place['rating'] as num?)?.toDouble();
    final userRatings = place['user_ratings_total'] as int?;
    final openNow = place['open_now'] as bool?;
    final photoUrl = place['photo_url'] as String?;

    return GestureDetector(
      onTap: () => _openPlaceDetail(place),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF1A2035),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius:
                  const BorderRadius.horizontal(left: Radius.circular(14)),
              child: SizedBox(
                width: 80,
                height: 80,
                child: photoUrl != null && photoUrl.isNotEmpty
                    ? Image.network(photoUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _photoPlaceholder())
                    : _photoPlaceholder(),
              ),
            ),
            Expanded(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                    if (vicinity != null) ...[
                      const SizedBox(height: 3),
                      Text(vicinity,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Color(0xFF888888), fontSize: 11)),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (rating != null) ...[
                          const Icon(Icons.star_rounded,
                              color: Color(0xFFFFD700), size: 13),
                          const SizedBox(width: 3),
                          Text(rating.toStringAsFixed(1),
                              style: const TextStyle(
                                  color: Color(0xFFCCCCCC), fontSize: 11)),
                          if (userRatings != null) ...[
                            const SizedBox(width: 2),
                            Text('($userRatings)',
                                style: const TextStyle(
                                    color: Color(0xFF666666), fontSize: 10)),
                          ],
                        ],
                        const Spacer(),
                        if (openNow != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: openNow
                                  ? const Color(0xFF40C9A2)
                                      .withValues(alpha: 0.15)
                                  : Colors.redAccent
                                      .withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              openNow ? 'Open' : 'Closed',
                              style: TextStyle(
                                  color: openNow
                                      ? const Color(0xFF40C9A2)
                                      : Colors.redAccent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(right: 10),
              child: Icon(Icons.chevron_right,
                  color: Color(0xFF555555), size: 18),
            ),
          ],
        ),
      ),
    );
  }

  Widget _photoPlaceholder() {
    return Container(
      color: const Color(0xFF2176FF).withValues(alpha: 0.08),
      child: const Center(
          child: Icon(Icons.image_outlined,
              color: Color(0xFF2176FF), size: 24)),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined,
                color: Color(0xFF555555), size: 48),
            const SizedBox(height: 16),
            Text(_error!,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(color: Color(0xFFCCCCCC), fontSize: 13)),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: _loadAll,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 24, vertical: 10),
                decoration: BoxDecoration(
                  color:
                      const Color(0xFF2176FF).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: const Color(0xFF2176FF)
                          .withValues(alpha: 0.5)),
                ),
                child: const Text('Retry',
                    style: TextStyle(
                        color: Color(0xFF33A1FD), fontSize: 13)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Place detail bottom sheet ─────────────────────────────────────────────────

class _PlaceDetailSheet extends StatefulWidget {
  final Map<String, dynamic> place;
  final double originLat;
  final double originLng;

  const _PlaceDetailSheet({
    required this.place,
    required this.originLat,
    required this.originLng,
  });

  @override
  State<_PlaceDetailSheet> createState() => _PlaceDetailSheetState();
}

class _PlaceDetailSheetState extends State<_PlaceDetailSheet> {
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
    final name =
        (_details?['name'] ?? place['name']) as String? ?? '—';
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
    final totalRatings =
        (_details?['user_ratings_total'] ?? place['user_ratings_total'])
            as int?;

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (_, controller) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFF141C2E),
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            _handle(),
            if (photoUrl != null && photoUrl.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  photoUrl,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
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
                          ? const Color(0xFF40C9A2)
                              .withValues(alpha: 0.15)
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
              _infoRow(
                Icons.directions_car_outlined,
                const Color(0xFF33A1FD),
                '${_distance!['distance_text']} · ${_distance!['duration_text']}',
              ),
              const SizedBox(height: 4),
            ],
            if (address != null)
              _infoRow(Icons.location_on_outlined,
                  const Color(0xFF888888), address),
            if (phone != null)
              _infoRow(Icons.phone_outlined,
                  const Color(0xFF40C9A2), phone),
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
                    color: const Color(0xFF2176FF).withValues(alpha: 0.1),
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

// ── Smart day plan bottom sheet ───────────────────────────────────────────────

class _SmartPlanSheet extends StatefulWidget {
  final double lat;
  final double lng;

  const _SmartPlanSheet({required this.lat, required this.lng});

  @override
  State<_SmartPlanSheet> createState() => _SmartPlanSheetState();
}

class _SmartPlanSheetState extends State<_SmartPlanSheet> {
  Map<String, dynamic>? _plan;
  Map<String, dynamic>? _route;
  bool _isLoading = true;
  bool _isCalcRoute = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadPlan();
  }

  Future<void> _loadPlan() async {
    setState(() { _isLoading = true; _error = null; });
    try {
      final data =
          await ApiService.getSmartDayPlan(lat: widget.lat, lng: widget.lng);
      if (mounted) setState(() { _plan = data; _isLoading = false; });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _isLoading = false; });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Could not build smart plan.';
          _isLoading = false;
        });
      }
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
        .map((p) => {
              'name': p['name'] as String? ?? '',
              'lat': p['lat'],
              'lng': p['lng'],
            })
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

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (_, controller) => Container(
        decoration: const BoxDecoration(
          color: Color(0xFF141C2E),
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: _isLoading
            ? const Center(
                child:
                    CircularProgressIndicator(color: Color(0xFF33A1FD)))
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(_error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: Color(0xFFCCCCCC), fontSize: 13)),
                    ),
                  )
                : _buildContent(controller),
      ),
    );
  }

  Widget _buildContent(ScrollController ctrl) {
    final plan = _plan!;
    final explanation = plan['weather_explanation'] as String?;
    final places = (plan['places_to_visit'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    final restaurants = (plan['recommended_restaurants'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    final totalPlaces = plan['total_places'] as int?;
    final travelMin =
        (plan['travel_time_minutes'] as num?)?.toDouble();

    return ListView(
      controller: ctrl,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        _handle(),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [Color(0xFF2176FF), Color(0xFF33A1FD)]),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.auto_awesome,
                  color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Smart Day Plan',
                      style: TextStyle(
                          color: Color(0xFFFDFFFC),
                          fontSize: 16,
                          fontWeight: FontWeight.w700)),
                  Text('Weather-aware · Real-time',
                      style: TextStyle(
                          color: Color(0xFF888888), fontSize: 11)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            if (totalPlaces != null) ...[
              _statChip(Icons.place_outlined, '$totalPlaces places',
                  const Color(0xFF2176FF)),
              const SizedBox(width: 8),
            ],
            if (travelMin != null)
              _statChip(
                  Icons.schedule_outlined,
                  '~${(travelMin / 60).toStringAsFixed(1)} h travel',
                  const Color(0xFF40C9A2)),
          ],
        ),
        if (explanation != null && explanation.isNotEmpty) ...[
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
        if (places.isNotEmpty) ...[
          const SizedBox(height: 16),
          _sectionLabel('PLACES TO VISIT'),
          const SizedBox(height: 8),
          ...places.asMap().entries.map((e) =>
              _smartTile(e.key + 1, e.value, const Color(0xFF40C9A2))),
        ],
        if (restaurants.isNotEmpty) ...[
          const SizedBox(height: 16),
          _sectionLabel('FOOD & RESTAURANTS'),
          const SizedBox(height: 8),
          ...restaurants.asMap().entries.map((e) =>
              _smartTile(e.key + 1, e.value, const Color(0xFFFF8C00))),
        ],
        const SizedBox(height: 20),
        if (_route != null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF40C9A2).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                  color: const Color(0xFF40C9A2).withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                const Icon(Icons.route_outlined,
                    color: Color(0xFF40C9A2), size: 18),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        'Total: ${_route!['total_distance_km']} km',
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
                  _isCalcRoute
                      ? 'Calculating…'
                      : 'Calculate Full Route',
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
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _smartTile(int index, Map<String, dynamic> place, Color accent) {
    final name = place['name'] as String? ?? '—';
    final vicinity = place['vicinity'] as String?;
    final rating = (place['rating'] as num?)?.toDouble();
    final photoUrl = place['photo_url'] as String?;
    final openNow = place['open_now'] as bool?;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2035),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Center(
                child: Text('$index',
                    style: TextStyle(
                        color: accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700))),
          ),
          const SizedBox(width: 10),
          if (photoUrl != null && photoUrl.isNotEmpty) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.network(photoUrl,
                  width: 44,
                  height: 44,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink()),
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
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (rating != null) ...[
                const Icon(Icons.star_rounded,
                    color: Color(0xFFFFD700), size: 12),
                Text(rating.toStringAsFixed(1),
                    style: const TextStyle(
                        color: Color(0xFFCCCCCC), fontSize: 11)),
              ],
              if (openNow != null)
                Text(
                  openNow ? 'Open' : 'Closed',
                  style: TextStyle(
                      color: openNow
                          ? const Color(0xFF40C9A2)
                          : Colors.redAccent,
                      fontSize: 10,
                      fontWeight: FontWeight.w600),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Shared helpers ────────────────────────────────────────────────────────────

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
