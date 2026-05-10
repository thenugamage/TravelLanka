import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import '../l10n/app_localizations.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import 'chat_screen.dart';
import 'dayout_screen.dart';
import 'explore_screen.dart';
import 'nearby_screen.dart';
import 'news_screen.dart';
import 'trip_onboarding_screen.dart';
import 'profile_screen.dart';
import 'rules_screen.dart';
import 'saved_trips_screen.dart';
import 'smart_planner_screen.dart';
import 'weather_screen.dart';
import 'distance_calculator_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  String _userName = 'Traveller';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUser();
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
      backgroundColor: const Color(0xFF141115),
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
                colors: [Color(0xFF1A2340), Color(0xFF141115)],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SvgPicture.asset('assets/images/logo.svg', width: 120),
                const SizedBox(height: 20),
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
                            color: const Color(0xFF2176FF).withValues(alpha: 0.4),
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
                  color: const Color(0xFF33A1FD),
                  onTap: () {
                    Navigator.pop(context);
                    _push(const ChatScreen());
                  },
                ),
                _drawerItem(
                  icon: Icons.map_outlined,
                  label: loc.planTrip,
                  color: const Color(0xFF33A1FD),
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
                    _push(const DayOutScreen());
                  },
                ),
                _drawerItem(
                  icon: Icons.explore_outlined,
                  label: loc.explore,
                  color: const Color(0xFF40C9A2),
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
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: 0.12),
        ),
        child: Icon(icon, color: color, size: 17),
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
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1A2340), Color(0xFF141115)],
          stops: [0.0, 0.45],
        ),
      ),
    );
  }

  Widget _buildContent() {
    return Column(
      children: [
        const SizedBox(height: 16),
        _buildHeader(),
        const SizedBox(height: 18),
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
            onTap: () => _scaffoldKey.currentState?.openDrawer(),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF2176FF).withValues(alpha: 0.08),
                border: Border.all(
                    color: const Color(0xFF2176FF).withValues(alpha: 0.25)),
              ),
              child: const Icon(Icons.menu_rounded,
                  color: Color(0xFF33A1FD), size: 20),
            ),
          ),
          const SizedBox(width: 12),
          SvgPicture.asset('assets/images/logo.svg', width: 100),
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
          _buildWelcomeCard(),
          const SizedBox(height: 12),
          _buildLocationCard(),
          const SizedBox(height: 14),

          // ── PRIMARY HERO: AI Travel Planner ─────────────────────────────
          _buildAiHeroCard(),

          const SizedBox(height: 10),

          // ── Secondary: Day Out ───────────────────────────────────────────
          _buildSecondaryHero(
            icon: Icons.wb_sunny_outlined,
            title: loc.planADayOut,
            subtitle: 'Quick local adventure',
            gradientColors: const [Color(0xFF3A1C08), Color(0xFF1E0E00)],
            borderColor: const Color(0xFFFF8C42),
            iconColor: const Color(0xFFFF8C42),
            onTap: () => _push(const DayOutScreen()),
          ),

          const SizedBox(height: 10),

          // ── Smart Day Planner strip ─────────────────────────────────────
          _buildSecondaryStrip(
            icon: Icons.auto_awesome,
            label: loc.smartDayPlanner,
            sublabel: 'Weather-aware plan with real-time places',
            color: const Color(0xFF33A1FD),
            onTap: () => _push(const SmartPlannerScreen()),
          ),

          const SizedBox(height: 18),
          Text(
            loc.quickActions.toUpperCase(),
            style: const TextStyle(
              color: Color(0xFFAAAAAA),
              fontSize: 11,
              fontWeight: FontWeight.w600,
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

  // ── Welcome card ─────────────────────────────────────────────────────────

  Widget _buildWelcomeCard() {
    final loc = AppLocalizations.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          width: double.infinity,
          padding:
              const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFF2176FF).withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
                color: const Color(0xFF2176FF).withValues(alpha: 0.28)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      loc.welcomeBack,
                      style: const TextStyle(
                          color: Color(0xFFAAAAAA), fontSize: 12),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _userName,
                      style: GoogleFonts.dancingScript(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFFDFFFC),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const Text('🌴', style: TextStyle(fontSize: 26)),
            ],
          ),
        ),
      ),
    );
  }

  // ── Location card ────────────────────────────────────────────────────────

  Widget _buildLocationCard() {
    return ListenableBuilder(
      listenable: LocationService.instance,
      builder: (ctx, _) {
        final strings = AppLocalizations.of(ctx);
        final loc = LocationService.instance.state;
        final isRequesting = loc.status == LocationStatus.requesting;
        final hasLocation = loc.hasLocation;
        final accent =
            hasLocation ? const Color(0xFF40C9A2) : const Color(0xFF2176FF);

        return ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: accent.withValues(alpha: 0.28)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent.withValues(alpha: 0.13),
                    ),
                    child: isRequesting
                        ? Padding(
                            padding: const EdgeInsets.all(8),
                            child: CircularProgressIndicator(
                                color: accent, strokeWidth: 2),
                          )
                        : Icon(
                            hasLocation
                                ? Icons.my_location
                                : Icons.location_searching,
                            color: accent,
                            size: 15),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hasLocation
                              ? strings.yourLocation
                              : strings.locationUnknown,
                          style: TextStyle(
                            color: accent,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                        Text(
                          hasLocation
                              ? loc.displayName
                              : loc.error ?? strings.detect,
                          style: const TextStyle(
                              color: Color(0xFFCCCCCC), fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (hasLocation) ...[
                    GestureDetector(
                      onTap: isRequesting
                          ? null
                          : () => LocationService.instance.getCurrentLocation(),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: accent.withValues(alpha: 0.12),
                          border: Border.all(
                              color: accent.withValues(alpha: 0.35)),
                        ),
                        child: isRequesting
                            ? Padding(
                                padding: const EdgeInsets.all(6),
                                child: CircularProgressIndicator(
                                    color: accent, strokeWidth: 1.5),
                              )
                            : Icon(Icons.refresh, color: accent, size: 13),
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => NearbyScreen(
                            lat: loc.position!.latitude,
                            lng: loc.position!.longitude,
                            locationName: loc.displayName,
                          ),
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(10),
                          border:
                              Border.all(color: accent.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.place_outlined, color: accent, size: 12),
                            const SizedBox(width: 3),
                            Text(strings.nearby,
                                style: TextStyle(
                                    color: accent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ),
                  ] else
                    GestureDetector(
                      onTap: isRequesting
                          ? null
                          : () => LocationService.instance.getCurrentLocation(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color:
                              const Color(0xFF2176FF).withValues(alpha: 0.13),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: const Color(0xFF2176FF)
                                  .withValues(alpha: 0.4)),
                        ),
                        child: Text(
                          isRequesting ? strings.detecting : strings.detect,
                          style: const TextStyle(
                              color: Color(0xFF33A1FD),
                              fontSize: 11,
                              fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ── AI Travel Planner — primary hero ──────────────────────────────────────

  Widget _buildAiHeroCard() {
    return GestureDetector(
      onTap: () => _push(const TripOnboardingScreen()),
      child: Container(
        width: double.infinity,
        height: 148,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1A2A5E), Color(0xFF0D1433)],
          ),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
              color: const Color(0xFF2176FF).withValues(alpha: 0.55),
              width: 1.2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2176FF).withValues(alpha: 0.22),
              blurRadius: 22,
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
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [Color(0xFF2176FF), Color(0xFF33A1FD)],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color:
                                  const Color(0xFF2176FF).withValues(alpha: 0.5),
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: const Icon(Icons.smart_toy_outlined,
                            color: Colors.white, size: 18),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'AI Travel Planner',
                        style: TextStyle(
                          color: Color(0xFF33A1FD),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  const Text(
                    'Plan your perfect\nSri Lanka trip with AI',
                    style: TextStyle(
                      color: Color(0xFFFDFFFC),
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Chat naturally • Get personalised itineraries',
                    style: TextStyle(
                      color: Color(0xFF8AABDD),
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF2176FF), Color(0xFF33A1FD)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF2176FF).withValues(alpha: 0.45),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.chat_bubble_outline, color: Colors.white, size: 22),
                  SizedBox(height: 4),
                  Text(
                    'Chat',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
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

  // ── Secondary hero card ───────────────────────────────────────────────────

  Widget _buildSecondaryHero({
    required IconData icon,
    required String title,
    required String subtitle,
    required List<Color> gradientColors,
    required Color borderColor,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 110,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradientColors,
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor.withValues(alpha: 0.50)),
          boxShadow: [
            BoxShadow(
              color: borderColor.withValues(alpha: 0.15),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: iconColor.withValues(alpha: 0.18),
              ),
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const Spacer(),
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFFFDFFFC),
                fontSize: 13,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                color: const Color(0xFFCCCCCC).withValues(alpha: 0.70),
                fontSize: 10,
                height: 1.3,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  // ── Secondary strip ───────────────────────────────────────────────────────

  Widget _buildSecondaryStrip({
    required IconData icon,
    required String label,
    required String sublabel,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: color.withValues(alpha: 0.28)),
            ),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: 0.15),
                  ),
                  child: Icon(icon, color: color, size: 15),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: const TextStyle(
                            color: Color(0xFFFDFFFC),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          )),
                      Text(sublabel,
                          style: TextStyle(
                            color: const Color(0xFFAAAAAA)
                                .withValues(alpha: 0.80),
                            fontSize: 11,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right,
                    color: color.withValues(alpha: 0.6), size: 16),
              ],
            ),
          ),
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

  Widget _buildActionCard(_ActionItem item) {
    return GestureDetector(
      onTap: item.onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF141115).withValues(alpha: 0.70),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color: item.color.withValues(alpha: 0.28), width: 1),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: item.color.withValues(alpha: 0.12),
                    boxShadow: [
                      BoxShadow(
                        color: item.glowColor.withValues(alpha: 0.20),
                        blurRadius: 8,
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
                    color: Color(0xFFFDFFFC),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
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
