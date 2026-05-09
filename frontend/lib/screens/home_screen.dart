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
import 'plan_trip_screen.dart';
import 'profile_screen.dart';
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
  String _userName = 'Traveller';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final name = await AuthService.getUserName();
    if (mounted) setState(() { _userName = name; _isLoading = false; });
  }

  Future<void> _openProfile() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ProfileScreen()),
    );
    _loadUser();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF141115),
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

  Widget _buildHeader() {
    final initials = _userName.trim().isNotEmpty
        ? _userName.trim().split(' ').map((w) => w[0]).take(2).join().toUpperCase()
        : '?';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22),
      child: Row(
        children: [
          SvgPicture.asset('assets/images/logo.svg', width: 110),
          const Spacer(),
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
                  initials,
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

          // ── Two dominant hero cards ──────────────────────────────────────
          Row(
            children: [
              Expanded(
                child: _buildHeroCard(
                  icon: Icons.map_outlined,
                  title: loc.planTrip,
                  subtitle: 'Build your Sri Lanka itinerary',
                  gradientColors: const [Color(0xFF1A3060), Color(0xFF0E1830)],
                  borderColor: Color(0xFF2176FF),
                  iconColor: const Color(0xFF33A1FD),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const PlanTripScreen()),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildHeroCard(
                  icon: Icons.wb_sunny_outlined,
                  title: loc.planADayOut,
                  subtitle: 'Quick spontaneous local adventure',
                  gradientColors: const [Color(0xFF3A1C08), Color(0xFF1E0E00)],
                  borderColor: Color(0xFFFF8C42),
                  iconColor: const Color(0xFFFF8C42),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const DayOutScreen()),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // ── Smart Day Planner — secondary strip ──────────────────────────
          _buildSecondaryStrip(
            icon: Icons.auto_awesome,
            label: loc.smartDayPlanner,
            sublabel: 'Weather-aware plan with real-time places',
            color: const Color(0xFF33A1FD),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SmartPlannerScreen()),
            ),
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

  // ── Compact welcome card ─────────────────────────────────────────────────

  Widget _buildWelcomeCard() {
    final loc = AppLocalizations.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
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
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(16),
                border:
                    Border.all(color: accent.withValues(alpha: 0.28)),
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
                          : () =>
                              LocationService.instance.getCurrentLocation(),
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
                          border: Border.all(
                              color: accent.withValues(alpha: 0.4)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.place_outlined,
                                color: accent, size: 12),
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
                          : () =>
                              LocationService.instance.getCurrentLocation(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2176FF)
                              .withValues(alpha: 0.13),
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

  // ── Hero card — dominant primary feature ─────────────────────────────────

  Widget _buildHeroCard({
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
        height: 128,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradientColors,
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor.withValues(alpha: 0.50)),
          boxShadow: [
            BoxShadow(
              color: borderColor.withValues(alpha: 0.18),
              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: iconColor.withValues(alpha: 0.18),
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const Spacer(),
            Text(
              title,
              style: const TextStyle(
                color: Color(0xFFFDFFFC),
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: TextStyle(
                color: const Color(0xFFCCCCCC).withValues(alpha: 0.75),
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

  // ── Secondary strip — lower-priority feature ─────────────────────────────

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
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(14),
              border:
                  Border.all(color: color.withValues(alpha: 0.28)),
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
                      Text(
                        label,
                        style: const TextStyle(
                          color: Color(0xFFFDFFFC),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        sublabel,
                        style: TextStyle(
                          color: const Color(0xFFAAAAAA)
                              .withValues(alpha: 0.80),
                          fontSize: 11,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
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

  // ── Quick actions grid (Plan Trip promoted, so 5 items remain) ────────────

  Widget _buildQuickActions() {
    final loc = AppLocalizations.of(context);
    void push(Widget w) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    final actions = [
      _ActionItem(
        icon: Icons.chat_bubble_outline,
        label: loc.aiChat,
        color: const Color(0xFF33A1FD),
        glowColor: const Color(0xFF33A1FD),
        onTap: () => push(const ChatScreen()),
      ),
      _ActionItem(
        icon: Icons.bookmark_outline,
        label: loc.savedLabel,
        color: const Color(0xFF40C9A2),
        glowColor: const Color(0xFF40C9A2),
        onTap: () => push(const SavedTripsScreen()),
      ),
      _ActionItem(
        icon: Icons.explore_outlined,
        label: loc.explore,
        color: const Color(0xFFA3F7B5),
        glowColor: const Color(0xFF40C9A2),
        onTap: () => push(const ExploreScreen()),
      ),
      _ActionItem(
        icon: Icons.wb_cloudy_outlined,
        label: loc.weatherLabel,
        color: const Color(0xFF33A1FD),
        glowColor: const Color(0xFF2176FF),
        onTap: () => push(const WeatherScreen()),
      ),
      _ActionItem(
        icon: Icons.route_outlined,
        label: loc.routeCalc,
        color: const Color(0xFFFFBE0B),
        glowColor: const Color(0xFFFFBE0B),
        onTap: () => push(const DistanceCalculatorScreen()),
      ),
    ];

    // 5 items: 2 + 2 + 1 (last row centred)
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.4,
      children: actions.map(_buildActionCard).toList(),
    );
  }

  Widget _buildActionCard(_ActionItem item) {
    return GestureDetector(
      onTap: item.onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF141115).withValues(alpha: 0.70),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: item.color.withValues(alpha: 0.28), width: 1),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: item.color.withValues(alpha: 0.12),
                    boxShadow: [
                      BoxShadow(
                        color: item.glowColor.withValues(alpha: 0.22),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Icon(item.icon, color: item.color, size: 20),
                ),
                const SizedBox(height: 7),
                Text(
                  item.label,
                  style: const TextStyle(
                    color: Color(0xFFFDFFFC),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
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
