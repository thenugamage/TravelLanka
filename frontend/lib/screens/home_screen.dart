import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../l10n/app_localizations.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../widgets/tourism_news_carousel.dart';
import 'chat_screen.dart';
import 'dayout_onboarding_screen.dart';
import 'explore_screen.dart';
import 'news_screen.dart';
import 'trip_onboarding_screen.dart';
import 'profile_screen.dart';
import 'rules_screen.dart';
import 'saved_trips_screen.dart';
import 'weather_screen.dart';
import 'distance_calculator_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import 'active_trip_screen.dart';
import 'emergency_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  String _userName = 'Traveller';
  bool _isLoading = true;

  bool _showLocationPrompt = false;
  bool _isDetectingLocation = false;
  static const _kLocPromptKey = 'loc_prompt_shown';

  Map<String, dynamic>? _currentWeather;
  bool _isFetchingWeather = false;

  Map<String, dynamic>? _activeTrip;

  @override
  void initState() {
    super.initState();
    _loadUser();
    _checkLocationPrompt();
    _loadActiveTrip();
    LocationService.instance.addListener(_onLocationChanged);
    // Fetch immediately if location is already cached
    if (LocationService.instance.state.hasLocation) _fetchHomeWeather();
  }

  @override
  void dispose() {
    LocationService.instance.removeListener(_onLocationChanged);
    super.dispose();
  }

  void _onLocationChanged() {
    if (LocationService.instance.state.hasLocation && _currentWeather == null) {
      _fetchHomeWeather();
    }
  }

  Future<void> _fetchHomeWeather() async {
    if (_isFetchingWeather) return;
    final pos = LocationService.instance.state.position;
    if (pos == null) return;
    setState(() => _isFetchingWeather = true);
    try {
      final data = await ApiService.getWeather(
        lat: pos.latitude,
        lng: pos.longitude,
      );
      if (mounted) setState(() => _currentWeather = data);
    } catch (_) {
      // silently fail — banner weather is non-critical
    } finally {
      if (mounted) setState(() => _isFetchingWeather = false);
    }
  }

  Future<void> _checkLocationPrompt() async {
    final prefs = await SharedPreferences.getInstance();
    final dismissed = prefs.getBool(_kLocPromptKey) ?? false;
    if (mounted) {
      setState(() {
        _showLocationPrompt =
            !dismissed && !LocationService.instance.state.hasLocation;
      });
    }
  }

  Future<void> _detectLocation() async {
    setState(() => _isDetectingLocation = true);
    await LocationService.instance.getCurrentLocation();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kLocPromptKey, true);
    if (mounted) {
      setState(() {
        _showLocationPrompt = false;
        _isDetectingLocation = false;
      });
    }
  }

  Future<void> _dismissLocationPrompt() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kLocPromptKey, true);
    if (mounted) {
      setState(() {
        _showLocationPrompt = false;
      });
    }
  }

  Future<void> _loadUser() async {
    final name = await AuthService.getUserName();
    if (mounted) {
      setState(() {
        _userName = name;
        _isLoading = false;
      });
    }
  }

  Future<void> _loadActiveTrip() async {
    try {
      final token = await AuthService.getToken();
      if (token == null || token.isEmpty) return;
      final session = await ApiService.getActiveTrip(token: token);
      if (session != null && mounted) {
        setState(
          () => _activeTrip = session['itinerary'] as Map<String, dynamic>?,
        );
      }
    } catch (_) {
      // No active trip — silently ignore 404
    }
  }

  Future<void> _openProfile() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
    _loadUser();
  }

  void _push(Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  String get _initials {
    final name = _userName.trim();
    if (name.isEmpty) return '?';
    return name.split(' ').map((w) => w[0]).take(2).join().toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFF9EC8DB),
      drawer: _buildDrawer(),
      body: Stack(
        children: [
          _buildBackground(),
          SafeArea(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF33A1FD)),
                  )
                : _buildContent(),
          ),
          // SOS button — compact, tap to expand quick-action panel
          const Positioned(
            bottom: 28,
            right: 20,
            child: _SOSButton(),
          ),
        ],
      ),
    );
  }

  // ── Navigation drawer ────────────────────────────────────────────────────

  Widget _buildDrawer() {
    final loc = AppLocalizations.of(context);
    return Drawer(
      backgroundColor: const Color(0xFF141115),
      child: Column(
        children: [
          // ── Drawer header ──────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 56, 20, 24),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color.fromARGB(255, 0, 0, 0), Color(0xFF141115)],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SvgPicture.asset('assets/images/logo2.svg', width: 120),
                const SizedBox(height: 80),
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2176FF), Color(0xFF40C9A2)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFF2176FF,
                            ).withValues(alpha: 0.4),
                            blurRadius: 12,
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          _initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _userName,
                            style: const TextStyle(
                              color: Color(0xFFFDFFFC),
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const Text(
                            'Explore Sri Lanka',
                            style: TextStyle(
                              color: Color(0xFF888888),
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // ── Drawer items ──────────────────────────────────────────────
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                _drawerItem(
                  icon: Icons.home_outlined,
                  label: 'Home',
                  color: const Color(0xFF33A1FD),
                  onTap: () => Navigator.pop(context),
                ),
                _drawerItem(
                  icon: Icons.smart_toy_outlined,
                  label: 'AI Travel Planner',
                  color: const Color(0xFFD03030),
                  onTap: () {
                    Navigator.pop(context);
                    _push(const ChatScreen());
                  },
                ),
                _drawerItem(
                  icon: Icons.map_outlined,
                  label: loc.planTrip,
                  color: const Color(0xFF2176FF),
                  onTap: () {
                    Navigator.pop(context);
                    _push(const TripOnboardingScreen());
                  },
                ),
                _drawerItem(
                  icon: Icons.wb_sunny_outlined,
                  label: loc.planADayOut,
                  color: const Color(0xFFFF8C42),
                  onTap: () {
                    Navigator.pop(context);
                    _push(const DayOutOnboardingScreen());
                  },
                ),
                _drawerItem(
                  icon: Icons.explore_outlined,
                  label: loc.explore,
                  color: const Color(0xFFA3F7B5),
                  onTap: () {
                    Navigator.pop(context);
                    _push(const ExploreScreen());
                  },
                ),
                _drawerItem(
                  icon: Icons.bookmark_outline,
                  label: loc.savedLabel,
                  color: const Color(0xFF40C9A2),
                  onTap: () {
                    Navigator.pop(context);
                    _push(const SavedTripsScreen());
                  },
                ),
                _drawerItem(
                  icon: Icons.flight_takeoff_rounded,
                  label: 'Ongoing Trip',
                  color: const Color(0xFF33A1FD),
                  badge: _activeTrip != null,
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ActiveTripScreen(),
                      ),
                    ).then((_) => _loadActiveTrip());
                  },
                ),
                _drawerItem(
                  icon: Icons.wb_cloudy_outlined,
                  label: loc.weatherLabel,
                  color: const Color(0xFF33A1FD),
                  onTap: () {
                    Navigator.pop(context);
                    _push(const WeatherScreen());
                  },
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  child: Divider(color: Color(0xFF2A3350)),
                ),
                _drawerItem(
                  icon: Icons.article_outlined,
                  label: 'Rules & Regulations',
                  color: const Color(0xFFFFBE0B),
                  onTap: () {
                    Navigator.pop(context);
                    _push(const RulesScreen());
                  },
                ),
                _drawerItem(
                  icon: Icons.newspaper_outlined,
                  label: 'Tourism News & Alerts',
                  color: const Color(0xFFE040FB),
                  onTap: () {
                    Navigator.pop(context);
                    _push(const NewsScreen());
                  },
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  child: Divider(color: Color(0xFF2A3350)),
                ),
                _drawerItem(
                  icon: Icons.person_outline,
                  label: loc.profile,
                  color: const Color(0xFF888888),
                  onTap: () {
                    Navigator.pop(context);
                    _openProfile();
                  },
                ),
              ],
            ),
          ),

          // ── Sign out ──────────────────────────────────────────────────
          Container(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFF2A3350))),
            ),
            child: _drawerItem(
              icon: Icons.logout_outlined,
              label: AppLocalizations.of(context).signOut,
              color: Colors.redAccent,
              onTap: () async {
                Navigator.pop(context);
                await AuthService.logout();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _drawerItem({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    bool badge = false,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.12),
            ),
            child: Icon(icon, color: color, size: 17),
          ),
          if (badge)
            Positioned(
              top: -2,
              right: -2,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF40C9A2),
                  border: Border.all(
                    color: const Color(0xFF141115),
                    width: 1.5,
                  ),
                ),
              ),
            ),
        ],
      ),
      title: Text(
        label,
        style: const TextStyle(
          color: Color(0xFFDDDDDD),
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      dense: true,
    );
  }

  // ── Background ───────────────────────────────────────────────────────────

  Widget _buildBackground() {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Full-page sky / landscape photo
        Image.asset(
          'assets/images/homepage-background.jpg',
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          errorBuilder: (_, _, _) =>
              const ColoredBox(color: Color.fromARGB(255, 201, 223, 234)),
        ),
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xCCE0ECFF), Color(0x9933A1FD)],
              stops: [0.0, 1.0],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildContent() {
    return Column(
      children: [
        const SizedBox(height: 12),
        _buildHeader(),
        const SizedBox(height: 14),
        Expanded(child: _buildBody()),
      ],
    );
  }

  // ── Header ───────────────────────────────────────────────────────────────

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Row(
        children: [
          // Hamburger menu
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _scaffoldKey.currentState?.openDrawer(),
            child: const Padding(
              padding: EdgeInsets.all(8),
              child: Icon(
                Icons.menu_rounded,
                color: Color(0xFF000000),
                size: 28,
              ),
            ),
          ),
          const Spacer(),
          SvgPicture.asset('assets/images/Logo2.svg', height: 65),
          const Spacer(),
          // Profile avatar
          GestureDetector(
            onTap: _openProfile,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFF2176FF), Color(0xFF40C9A2)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF2176FF).withValues(alpha: 0.35),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Center(
                child: Text(
                  _initials,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Body ─────────────────────────────────────────────────────────────────

  Widget _buildBody() {
    final loc = AppLocalizations.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildWelcomeBanner(),
          if (_activeTrip != null) ...[
            const SizedBox(height: 10),
            _buildActiveTripBanner(),
          ],
          if (_showLocationPrompt) ...[
            const SizedBox(height: 10),
            _buildLocationPrompt(),
          ],
          const SizedBox(height: 14),
          _buildTwoCardRow(),
          const SizedBox(height: 14),
          _buildAiHeroCard(),
          const SizedBox(height: 18),
          const TourismNewsCarousel(),
          const SizedBox(height: 18),
          Text(
            loc.quickActions.toUpperCase(),
            style: const TextStyle(
              color: Color(0xFF000000),
              fontSize: 15,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 12),
          _buildQuickActions(),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  // ── Weather helpers ───────────────────────────────────────────────────────

  IconData _weatherIcon(String condition) {
    switch (condition.toLowerCase()) {
      case 'clear':
        return Icons.wb_sunny_rounded;
      case 'rain':
      case 'drizzle':
        return Icons.water_drop_rounded;
      case 'thunderstorm':
        return Icons.thunderstorm_rounded;
      case 'snow':
        return Icons.ac_unit_rounded;
      case 'clouds':
        return Icons.cloud_rounded;
      default:
        return Icons.cloud_outlined;
    }
  }

  Color _weatherIconColor(String condition) {
    switch (condition.toLowerCase()) {
      case 'clear':
        return const Color(0xFFFFD54F);
      case 'rain':
      case 'drizzle':
        return const Color(0xFF64B5F6);
      case 'thunderstorm':
        return const Color(0xFFCE93D8);
      case 'snow':
        return Colors.white;
      default:
        return Colors.white70;
    }
  }

  // ── Welcome banner ────────────────────────────────────────────────────────

  Widget _buildWelcomeBanner() {
    final loc = AppLocalizations.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: 100,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/images/welcometab-bg.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.center,
              cacheWidth: 800,
              errorBuilder: (_, _, _) => Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF0A1628), Color(0xFF1C3050)],
                  ),
                ),
              ),
            ),
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [Color(0xA0000000), Color(0x40000000)],
                ),
              ),
            ),
            // Content — two-column layout
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── LEFT: welcome label + username ──────────────────────
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          loc.welcomeBack,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.82),
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          _userName,
                          style: GoogleFonts.dancingScript(
                            fontSize: 34,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  // ── RIGHT: weather temp + location ──────────────────────
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // Temperature / loading
                      if (_isFetchingWeather)
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: Colors.white54,
                          ),
                        )
                      else if (_currentWeather != null)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            _WeatherIcon(
                              iconCode:
                                  _currentWeather!['icon'] as String? ?? '',
                              condition:
                                  _currentWeather!['condition'] as String? ??
                                  '',
                              fallbackIcon: _weatherIcon(
                                _currentWeather!['condition'] as String? ?? '',
                              ),
                              fallbackColor: _weatherIconColor(
                                _currentWeather!['condition'] as String? ?? '',
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${(_currentWeather!['temperature'] as num?)?.round() ?? '--'}°C',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      const Spacer(),
                      // Location
                      ListenableBuilder(
                        listenable: LocationService.instance,
                        builder: (ctx, _) {
                          final locState = LocationService.instance.state;
                          if (locState.hasLocation) {
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.my_location_rounded,
                                  color: Colors.white70,
                                  size: 13,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  locState.nearestPlace ??
                                      AppLocalizations.of(ctx).locationUnknown,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(width: 5),
                                GestureDetector(
                                  onTap: _isDetectingLocation
                                      ? null
                                      : () => LocationService.instance
                                            .getCurrentLocation(),
                                  child: _isDetectingLocation
                                      ? const SizedBox(
                                          width: 11,
                                          height: 11,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 1.5,
                                            color: Colors.white54,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.refresh_rounded,
                                          color: Colors.white54,
                                          size: 13,
                                        ),
                                ),
                              ],
                            );
                          }
                          // No location — show tappable prompt
                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _isDetectingLocation
                                ? null
                                : _detectLocation,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_isDetectingLocation)
                                  const SizedBox(
                                    width: 11,
                                    height: 11,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 1.5,
                                      color: Color(0xFF33A1FD),
                                    ),
                                  )
                                else
                                  const Icon(
                                    Icons.location_on_outlined,
                                    color: Color(0xFF33A1FD),
                                    size: 13,
                                  ),
                                const SizedBox(width: 4),
                                Text(
                                  _isDetectingLocation
                                      ? 'Detecting...'
                                      : 'Tap to detect location',
                                  style: const TextStyle(
                                    color: Color(0xFF33A1FD),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Active trip banner ───────────────────────────────────────────────────

  Widget _buildActiveTripBanner() {
    final trip = _activeTrip!;
    final days = trip['days'] ?? trip['total_days'] ?? '?';
    final start = trip['start_location'] ?? trip['startLocation'] ?? '';
    final budget = trip['total_cost_lkr'] ?? trip['budget_lkr'];
    final budgetStr = budget != null
        ? 'LKR ${(budget as num) >= 1000 ? '${((budget) / 1000).round()}K' : budget}'
        : null;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ChatScreen()),
        ).then((_) => _loadActiveTrip());
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: const Color(0xFF0D1829),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF2176FF).withValues(alpha: 0.70),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2176FF).withValues(alpha: 0.18),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF2176FF).withValues(alpha: 0.18),
              ),
              child: const Icon(
                Icons.flight_takeoff_rounded,
                color: Color(0xFF33A1FD),
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Trip in progress',
                    style: TextStyle(
                      color: Color(0xFF33A1FD),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (start.isNotEmpty) start,
                      '$days days',
                      ?budgetStr,
                    ].join(' · '),
                    style: const TextStyle(
                      color: Color(0xFFDDDDDD),
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF2176FF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Continue',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Location prompt ──────────────────────────────────────────────────────

  Widget _buildLocationPrompt() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1A2340).withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF33A1FD).withValues(alpha: 0.35),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF33A1FD).withValues(alpha: 0.15),
            ),
            child: const Icon(
              Icons.my_location_rounded,
              color: Color(0xFF33A1FD),
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Enable live location',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Get personalised recommendations near you',
                  style: TextStyle(color: Colors.white54, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            children: [
              GestureDetector(
                onTap: _isDetectingLocation ? null : _detectLocation,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF33A1FD),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: _isDetectingLocation
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Detect',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: _dismissLocationPrompt,
                child: const Text(
                  'Not now',
                  style: TextStyle(color: Colors.white38, fontSize: 10),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Two card row (Explore + Plan a Day Out) ───────────────────────────────

  Widget _buildTwoCardRow() {
    final loc = AppLocalizations.of(context);
    // Body has horizontal padding of 20 each side; gap between cards is 12.
    final cardWidth = (MediaQuery.of(context).size.width - 40 - 12) / 2;
    const cardH = 125.0;
    const circleSize = 52.0;
    const pad = 9.0;
    const gap = 2.0;
    const titleSize = 15.0;
    const subtitleSize = 10.0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: cardWidth,
          child: _buildMiniHeroCard(
            svgAsset: 'assets/images/explore-icon.svg',
            iconCircleSize: circleSize,
            iconPadding: pad,
            iconGap: gap,
            titleFontSize: titleSize,
            subtitleFontSize: subtitleSize,
            cardHeight: cardH,
            title: loc.explore,
            subtitle: 'Explore Nearby Visiting Places',
            bgColor: const Color.fromARGB(207, 105, 179, 232),
            iconColor: const Color(0xFF111111),
            textColor: const Color(0xFF000000),
            onTap: () => _push(const ExploreScreen()),
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: cardWidth,
          child: _buildMiniHeroCard(
            svgAsset: 'assets/images/sunset icon.svg',
            iconCircleSize: circleSize,
            iconPadding: pad,
            iconGap: gap,
            titleFontSize: titleSize,
            subtitleFontSize: subtitleSize,
            cardHeight: cardH,
            title: loc.planADayOut,
            subtitle: 'Quick Local Adventure',
            bgColor: const Color(0xFFD98B5A),
            iconColor: const Color(0xFF2C0E00),
            textColor: const Color(0xFF2C0E00),
            onTap: () => _push(const DayOutOnboardingScreen()),
          ),
        ),
      ],
    );
  }

  Widget _buildMiniHeroCard({
    IconData? icon,
    String? svgAsset,
    double iconPadding = 10,
    double iconCircleSize = 50,
    Color? iconBgColor,
    double iconGap = 8,
    double titleFontSize = 13,
    double subtitleFontSize = 10,
    double cardHeight = 128,
    required String title,
    required String subtitle,
    required Color bgColor,
    required Color iconColor,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: cardHeight,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(18),
        ),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: iconCircleSize,
              height: iconCircleSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: iconBgColor,
              ),
              child: svgAsset != null
                  ? Padding(
                      padding: EdgeInsets.all(iconPadding),
                      child: SvgPicture.asset(
                        svgAsset,
                        colorFilter: ColorFilter.mode(
                          iconColor,
                          BlendMode.srcIn,
                        ),
                      ),
                    )
                  : Icon(icon, color: iconColor, size: 24),
            ),
            SizedBox(height: iconGap),
            Text(
              title,
              style: TextStyle(
                color: textColor,
                fontSize: titleFontSize,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: TextStyle(
                color: textColor.withValues(alpha: 0.65),
                fontSize: subtitleFontSize,
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  // ── AI Travel Planner — primary hero ──────────────────────────────────────

  Widget _buildAiHeroCard() {
    return GestureDetector(
      onTap: () => _push(const TripOnboardingScreen()),
      child: Container(
        width: double.infinity,
        height: 160,
        decoration: BoxDecoration(
          color: const Color(0xFF0F1117),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // ── Top label row ──────────────────────────
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD03030),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: SvgPicture.asset(
                            'assets/images/chatbot.svg',
                            colorFilter: const ColorFilter.mode(
                              Colors.white,
                              BlendMode.srcIn,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'AI Travel Planner',
                        style: GoogleFonts.dancingScript(
                          color: const Color(0xFFE05050),
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  // ── Headline ───────────────────────────────
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(
                        color: Color(0xFFFDFFFC),
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                      ),
                      children: [
                        TextSpan(
                          text: 'Plan your perfect\nSri Lanka trip with ',
                        ),
                        TextSpan(
                          text: 'AI',
                          style: TextStyle(color: Color(0xFFE05050)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            // ── Chat button ───────────────────────────────────
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                color: const Color(0xFFD03030),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFD03030).withValues(alpha: 0.50),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SvgPicture.asset(
                    'assets/images/chat logo.svg',
                    width: 34,
                    height: 34,
                    colorFilter: const ColorFilter.mode(
                      Colors.white,
                      BlendMode.srcIn,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Chat',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Quick actions ─────────────────────────────────────────────────────────

  Widget _buildQuickActions() {
    final loc = AppLocalizations.of(context);
    final actions = [
      _ActionItem(
        icon: Icons.bookmark_outline,
        label: loc.savedLabel,
        color: const Color(0xFF40C9A2),
        glowColor: const Color(0xFF40C9A2),
        onTap: () => _push(const SavedTripsScreen()),
      ),
      _ActionItem(
        icon: Icons.explore_outlined,
        label: loc.explore,
        color: const Color(0xFFA3F7B5),
        glowColor: const Color(0xFF40C9A2),
        onTap: () => _push(const ExploreScreen()),
      ),
      _ActionItem(
        icon: Icons.wb_cloudy_outlined,
        label: loc.weatherLabel,
        color: const Color(0xFF33A1FD),
        glowColor: const Color(0xFF2176FF),
        onTap: () => _push(const WeatherScreen()),
      ),
      _ActionItem(
        icon: Icons.route_outlined,
        label: loc.routeCalc,
        color: const Color(0xFFFFBE0B),
        glowColor: const Color(0xFFFFBE0B),
        onTap: () => _push(const DistanceCalculatorScreen()),
      ),
      _ActionItem(
        icon: Icons.article_outlined,
        label: 'Rules',
        color: const Color(0xFFFF8C42),
        glowColor: const Color(0xFFFF8C42),
        onTap: () => _push(const RulesScreen()),
      ),
      _ActionItem(
        icon: Icons.newspaper_outlined,
        label: 'News',
        color: const Color(0xFFE040FB),
        glowColor: const Color(0xFFE040FB),
        onTap: () => _push(const NewsScreen()),
      ),
    ];

    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.2,
      children: actions.map(_buildActionCard).toList(),
    );
  }

  Widget _buildActionCard(_ActionItem item) => _ActionCard(item: item);
}

class _ActionItem {
  final IconData icon;
  final String label;
  final Color color;
  final Color glowColor;
  final VoidCallback onTap;
  const _ActionItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.glowColor,
    required this.onTap,
  });
}

class _ActionCard extends StatefulWidget {
  final _ActionItem item;
  const _ActionCard({required this.item});

  @override
  State<_ActionCard> createState() => _ActionCardState();
}

class _ActionCardState extends State<_ActionCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return GestureDetector(
      onTap: item.onTap,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.91 : 1.0,
        duration: _pressed
            ? const Duration(milliseconds: 100)
            : const Duration(milliseconds: 200),
        curve: _pressed ? Curves.easeIn : Curves.elasticOut,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            decoration: BoxDecoration(
              color: _pressed
                  ? const Color(0xFF0D1120)
                  : const Color(0xFF111827).withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: item.color.withValues(alpha: _pressed ? 0.75 : 0.45),
                width: 1.2,
              ),
              boxShadow: _pressed
                  ? []
                  : [
                      BoxShadow(
                        color: item.glowColor.withValues(alpha: 0.15),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: item.color.withValues(alpha: _pressed ? 0.30 : 0.18),
                    boxShadow: [
                      BoxShadow(
                        color: item.glowColor.withValues(
                          alpha: _pressed ? 0.45 : 0.25,
                        ),
                        blurRadius: _pressed ? 14 : 8,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Icon(item.icon, color: item.color, size: 18),
                ),
                const SizedBox(height: 6),
                Text(
                  item.label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WeatherIcon extends StatelessWidget {
  final String iconCode;
  final String condition;
  final IconData fallbackIcon;
  final Color fallbackColor;

  const _WeatherIcon({
    required this.iconCode,
    required this.condition,
    required this.fallbackIcon,
    required this.fallbackColor,
  });

  @override
  Widget build(BuildContext context) {
    if (iconCode.isEmpty) {
      return Icon(fallbackIcon, color: fallbackColor, size: 22);
    }
    return Image.network(
      'https://openweathermap.org/img/wn/$iconCode@2x.png',
      width: 30,
      height: 30,
      errorBuilder: (_, _, _) =>
          Icon(fallbackIcon, color: fallbackColor, size: 22),
    );
  }
}

// ── SOS Floating Button ───────────────────────────────────────────────────────
//
// Compact dark-red button that expands on tap to show a mini quick-action
// panel: full Emergency screen, Police (119), Ambulance (110).
// Designed to be accessible but visually secondary to the main travel UI.

class _SOSButton extends StatefulWidget {
  const _SOSButton();

  @override
  State<_SOSButton> createState() => _SOSButtonState();
}

class _SOSButtonState extends State<_SOSButton>
    with SingleTickerProviderStateMixin {
  bool _expanded = false;
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _scale = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack);
    _fade  = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
    _expanded ? _ctrl.forward() : _ctrl.reverse();
  }

  void _collapse() {
    if (_expanded) _toggle();
  }

  Future<void> _callNumber(String number) async {
    _collapse();
    final uri = Uri.parse('tel:$number');
    if (await canLaunchUrl(uri)) launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // ── Expanded quick-action panel ──────────────────────────────────
        FadeTransition(
          opacity: _fade,
          child: ScaleTransition(
            scale: _scale,
            alignment: Alignment.bottomRight,
            child: _buildPanel(context),
          ),
        ),
        const SizedBox(height: 10),
        // ── Compact SOS trigger ──────────────────────────────────────────
        GestureDetector(
          onTap: _toggle,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: _expanded
                    ? [const Color(0xFF5C1A1A), const Color(0xFF2E0A0A)]
                    : [const Color(0xFF7B2020), const Color(0xFF3D0F0F)],
              ),
              border: Border.all(
                color: const Color(0xFF9B2C2C).withValues(alpha: 0.40),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF1A0000).withValues(alpha: 0.40),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  _expanded
                      ? Icons.close_rounded
                      : Icons.health_and_safety_outlined,
                  color: const Color(0xFFFFCDD2),
                  size: 18,
                ),
                if (!_expanded)
                  const Text(
                    'SOS',
                    style: TextStyle(
                      color: Color(0xFFFFCDD2),
                      fontSize: 7,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPanel(BuildContext context) {
    return Container(
      width: 210,
      margin: const EdgeInsets.only(bottom: 0),
      decoration: BoxDecoration(
        color: const Color(0xFF130808).withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF7B2020).withValues(alpha: 0.35),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.40),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 8),
            child: Row(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF7B2020).withValues(alpha: 0.30),
                  ),
                  child: const Icon(
                    Icons.health_and_safety_outlined,
                    size: 12,
                    color: Color(0xFFE57373),
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'EMERGENCY HELP',
                  style: TextStyle(
                    color: Color(0xFFE57373),
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ],
            ),
          ),
          Container(height: 1, color: const Color(0xFF3D1212)),
          // Full emergency screen
          _panelItem(
            icon: Icons.emergency_outlined,
            label: 'Emergency Assistance',
            sub: 'Nearby hospitals & services',
            onTap: () {
              _collapse();
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EmergencyScreen()),
              );
            },
          ),
          Container(height: 1, color: const Color(0xFF2A0F0F)),
          // Police
          _panelItem(
            icon: Icons.local_police_outlined,
            label: 'Call Police',
            sub: '119',
            onTap: () => _callNumber('119'),
          ),
          Container(height: 1, color: const Color(0xFF2A0F0F)),
          // Ambulance
          _panelItem(
            icon: Icons.medical_services_outlined,
            label: 'Call Ambulance',
            sub: '110',
            onTap: () => _callNumber('110'),
          ),
        ],
      ),
    );
  }

  Widget _panelItem({
    required IconData icon,
    required String label,
    required String sub,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 16, color: const Color(0xFFE57373)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Color(0xFFF5F5F5),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    sub,
                    style: const TextStyle(
                      color: Color(0xFF8899AA),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 14,
              color: Color(0xFF556677),
            ),
          ],
        ),
      ),
    );
  }
}
