import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../l10n/app_localizations.dart';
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
  bool _locationPromptDismissed = false;
  bool _isDetectingLocation = false;
  static const _kLocPromptKey = 'loc_prompt_shown';

  @override
  void initState() {
    super.initState();
    _loadUser();
    _checkLocationPrompt();
  }

  Future<void> _checkLocationPrompt() async {
    final prefs = await SharedPreferences.getInstance();
    final dismissed = prefs.getBool(_kLocPromptKey) ?? false;
    if (mounted) {
      setState(() {
        _locationPromptDismissed = dismissed;
        _showLocationPrompt = !dismissed && !LocationService.instance.state.hasLocation;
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
        _locationPromptDismissed = true;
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
        _locationPromptDismissed = true;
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
                    _push(const DayOutOnboardingScreen());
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
    return Stack(
      fit: StackFit.expand,
      children: [
        // Full-page sky / landscape photo
        Image.asset(
          'assets/images/homepage-background.png',
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF9EC8DB)),
        ),
        // Subtle gradient — keeps the bright sky feel while ensuring
        // card text stays legible at the bottom of the scroll area.
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x00000000), // fully transparent at top
                Color(0x40000000), // 25 % dark at bottom
              ],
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
            onTap: () => _scaffoldKey.currentState?.openDrawer(),
            child: const Icon(
              Icons.menu_rounded,
              color: Color(0xFF000000),
              size: 28,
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

  // ── Welcome banner ────────────────────────────────────────────────────────

  Widget _buildWelcomeBanner() {
    final loc = AppLocalizations.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: 119,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Background image (winding road with light trails)
            Image.asset(
              'assets/images/welcometab-bg.jpg',
              fit: BoxFit.cover,
              alignment: Alignment.center,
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
            // Light overlay so road image shows through clearly
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x28000000), // ~16% at top
                    Color(0x8A000000), // ~54% at bottom for text legibility
                  ],
                ),
              ),
            ),
            // Content
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        loc.welcomeBack,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.82),
                          fontSize: 13,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      ListenableBuilder(
                        listenable: LocationService.instance,
                        builder: (_, _) {
                          final locState = LocationService.instance.state;
                          if (!locState.hasLocation)
                            return const SizedBox.shrink();
                          return Row(
                            children: [
                              const Icon(
                                Icons.location_on,
                                color: Colors.white70,
                                size: 14,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                locState.nearestPlace ?? '',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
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
                  const SizedBox(height: 6),
                  ListenableBuilder(
                    listenable: LocationService.instance,
                    builder: (ctx, _) {
                      final locState = LocationService.instance.state;
                      final name = locState.hasLocation
                          ? locState.displayName
                          : AppLocalizations.of(ctx).locationUnknown;
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          const Icon(
                            Icons.location_on,
                            color: Colors.white70,
                            size: 13,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            name,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (_locationPromptDismissed) ...[
                            const SizedBox(width: 5),
                            GestureDetector(
                              onTap: _isDetectingLocation
                                  ? null
                                  : () => LocationService.instance.getCurrentLocation(),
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
                        ],
                      );
                    },
                  ),
                ],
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
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                  ),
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
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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
                  style: TextStyle(
                    color: Colors.white38,
                    fontSize: 10,
                  ),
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
    return Row(
      children: [
        Expanded(
          child: _buildMiniHeroCard(
            icon: Icons.explore_outlined,
            title: loc.explore,
            subtitle: 'Explore Nearby Visiting Places',
            bgColor: const Color(0xFFB8D4E8),
            iconBgColor: Colors.white30,
            iconColor: const Color(0xFF1A4A72),
            textColor: const Color(0xFF0F2D4A),
            onTap: () => _push(const ExploreScreen()),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildMiniHeroCard(
            icon: Icons.wb_sunny_outlined,
            title: loc.planADayOut,
            subtitle: 'Quick Local Adventure',
            bgColor: const Color(0xFFD98B5A),
            iconBgColor: Colors.white24,
            iconColor: const Color(0xFF4A1800),
            textColor: const Color(0xFF2C0E00),
            onTap: () => _push(const DayOutOnboardingScreen()),
          ),
        ),
      ],
    );
  }

  Widget _buildMiniHeroCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color bgColor,
    required Color iconBgColor,
    required Color iconColor,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 128,
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(18),
        ),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: iconBgColor,
              ),
              child: Icon(icon, color: iconColor, size: 24),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                color: textColor,
                fontSize: 13,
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
                fontSize: 10,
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
        height: 140,
        decoration: BoxDecoration(
          color: const Color(0xFF1A1A1A),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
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
                children: [
                  Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(
                            0xFFD94040,
                          ).withValues(alpha: 0.20),
                        ),
                        child: const Icon(
                          Icons.smart_toy_outlined,
                          color: Color(0xFFE05050),
                          size: 17,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'AI Travel Planner',
                        style: TextStyle(
                          color: Color(0xFFE05050),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          fontStyle: FontStyle.italic,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(
                        color: Color(0xFFFDFFFC),
                        fontSize: 17,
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
            const SizedBox(width: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFE05A1A),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFE05A1A).withValues(alpha: 0.45),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.chat_bubble_outline,
                    color: Colors.white,
                    size: 22,
                  ),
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
                color: item.color.withValues(alpha: 0.28),
                width: 1,
              ),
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
