import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';

import '../services/api_service.dart';
import '../services/location_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Constants
// ─────────────────────────────────────────────────────────────────────────────

const _kBg        = Color(0xFF0E1320);
const _kCard      = Color(0xFF141C2E);
const _kCardBorder= Color(0xFF1E2A44);
const _kRed       = Color(0xFFEF4444);
const _kBlue      = Color(0xFF2176FF);
const _kTeal      = Color(0xFF40C9A2);
const _kOrange    = Color(0xFFD98B5A);
const _kGrey      = Color(0xFF8899AA);

// Sri Lanka emergency numbers (source: lankaislandproperties.com)
const _kPoliceNum        = '119';
const _kAmbulanceNum     = '110';  // Ambulance & Fire & Rescue
const _kTouristPoliceNum = '0112421052';

// Full emergency contacts directory
const _kEmergencyContacts = [
  _EmContact('Police Emergency',          '119',          Icons.local_police_rounded,        Color(0xFF3B82F6), 'National'),
  _EmContact('Police Emergency (Alt)',    '118',          Icons.local_police_outlined,       Color(0xFF3B82F6), 'National'),
  _EmContact('Ambulance & Fire Rescue',   '110',          Icons.medical_services_rounded,    Color(0xFFEF4444), 'National'),
  _EmContact('Suwa Seriya Ambulance',     '1990',         Icons.airport_shuttle_rounded,      Color(0xFFEF4444), 'Medical'),
  _EmContact('National Hospital Hotline', '1959',         Icons.local_hospital_rounded,      Color(0xFF40C9A2), 'Medical'),
  _EmContact('Accident Service – Colombo','0112691111',   Icons.emergency_rounded,           Color(0xFF40C9A2), 'Medical'),
  _EmContact('Tourist Police HQ',         '0112421052',   Icons.shield_rounded,              Color(0xFFD98B5A), 'Tourist'),
  _EmContact('Police HQ',                 '0112421111',   Icons.account_balance_rounded,     Color(0xFF3B82F6), 'Police'),
  _EmContact('Emergency Police Mobile',   '0115717171',   Icons.directions_car_rounded,      Color(0xFF3B82F6), 'Police'),
  _EmContact('Fire & Ambulance Colombo',  '0112422222',   Icons.local_fire_department_rounded,Color(0xFFFF7043),'Fire'),
  _EmContact('Government Info Centre',    '1919',         Icons.info_rounded,                Color(0xFF8B5CF6), 'Info'),
  _EmContact('Immigration Department',    '0112264444',   Icons.flight_rounded,              Color(0xFF8B5CF6), 'Info'),
];

// Tourist police regional units
const _kRegionalTouristPolice = [
  _EmContact('Tourist Police – Kandy',          '0813837392',  Icons.location_on_rounded, Color(0xFFD98B5A), 'Kandy'),
  _EmContact('Tourist Police – Colombo (Mt Lav)','0112738351', Icons.location_on_rounded, Color(0xFFD98B5A), 'Colombo'),
  _EmContact('Tourist Police – Sigiriya',        '0664930327', Icons.location_on_rounded, Color(0xFFD98B5A), 'Sigiriya'),
  _EmContact('Tourist Police – Hikkaduwa',       '0912275545', Icons.location_on_rounded, Color(0xFFD98B5A), 'Hikkaduwa'),
  _EmContact('Tourist Police – Negombo',         '0312275555', Icons.location_on_rounded, Color(0xFFD98B5A), 'Negombo'),
  _EmContact('Tourist Police – Anuradhapura',    '0113133686', Icons.location_on_rounded, Color(0xFFD98B5A), 'Anuradhapura'),
  _EmContact('Tourist Police – Polonnaruwa',     '0272223099', Icons.location_on_rounded, Color(0xFFD98B5A), 'Polonnaruwa'),
  _EmContact('Tourist Police – Arugambay',       '0113081044', Icons.location_on_rounded, Color(0xFFD98B5A), 'Arugambay'),
  _EmContact('Tourist Police – Aluthgama',       '0342276049', Icons.location_on_rounded, Color(0xFFD98B5A), 'Aluthgama'),
  _EmContact('Tourist Police – Kalukuda',        '0652257707', Icons.location_on_rounded, Color(0xFFD98B5A), 'Kalutara'),
  _EmContact('Tourist Police – Pinnawala',       '0767195607', Icons.location_on_rounded, Color(0xFFD98B5A), 'Pinnawala'),
];

// Simple data class for a contact entry
class _EmContact {
  final String name;
  final String number;
  final IconData icon;
  final Color color;
  final String tag;
  const _EmContact(this.name, this.number, this.icon, this.color, this.tag);
}

// ─────────────────────────────────────────────────────────────────────────────
// Transport cost estimates (LKR per km) — approximate Sri Lanka rates 2026
// ─────────────────────────────────────────────────────────────────────────────

double _estimateTukCost(double km) => math.max(80, km * 60).roundToDouble();
double _estimateTaxiCost(double km) => math.max(200, km * 100).roundToDouble();
double _estimateBusCost(double km) => math.max(30, km * 15).roundToDouble();

// ─────────────────────────────────────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────────────────────────────────────

class EmergencyScreen extends StatefulWidget {
  /// Optional preset coordinates — when provided the screen skips GPS resolution
  /// and loads nearby services for this destination directly (used from trip plan).
  final double? presetLat;
  final double? presetLng;
  final String? presetLocationName;

  const EmergencyScreen({
    super.key,
    this.presetLat,
    this.presetLng,
    this.presetLocationName,
  });

  @override
  State<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends State<EmergencyScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  bool _loading = true;
  String? _error;
  Position? _position;

  List<dynamic> _hospitals  = [];
  List<dynamic> _pharmacies = [];
  List<dynamic> _police     = [];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    _init();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    setState(() { _loading = true; _error = null; });
    try {
      final pos = await _resolvePosition();
      if (pos == null) return; // _error already set inside _resolvePosition

      _position = pos;
      final data = await ApiService.getEmergencyNearby(
        lat: pos.latitude,
        lng: pos.longitude,
      );
      if (mounted) {
        setState(() {
          _hospitals  = data['hospitals']  as List<dynamic>? ?? [];
          _pharmacies = data['pharmacies'] as List<dynamic>? ?? [];
          _police     = data['police']     as List<dynamic>? ?? [];
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.statusCode == 404
            ? 'Emergency service not reachable.\nPlease restart the backend server and try again.'
            : 'Could not load nearby services: ${e.message}';
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  /// Resolves position — uses preset coordinates if provided (e.g. from trip plan),
  /// otherwise falls back to LocationService (laptop server in debug, GPS in release).
  Future<Position?> _resolvePosition() async {
    // Preset coordinates supplied by the trip plan — use directly
    if (widget.presetLat != null && widget.presetLng != null) {
      return Position(
        latitude: widget.presetLat!,
        longitude: widget.presetLng!,
        timestamp: DateTime.now(),
        accuracy: 0,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );
    }

    // Return immediately if LocationService already has a fresh fix
    final cached = LocationService.instance.state.position;
    if (cached != null) return cached;

    final result = await LocationService.instance.getCurrentLocation();

    if (result.position != null) return result.position;

    // LocationService sets a human-readable error on failure
    if (mounted) {
      setState(() {
        _error = result.error ?? 'Unable to determine your location.\nCheck that GPS is enabled and try again.';
        _loading = false;
      });
    }
    return null;
  }

  // ── Actions ────────────────────────────────────────────────────────────────

  Future<void> _callNumber(String number, String label) async {
    final confirmed = await _confirm(
      'Call $label?',
      'You are about to dial $number.',
      confirmLabel: 'Call $number',
      confirmColor: _kRed,
    );
    if (!confirmed) return;
    final uri = Uri.parse('tel:$number');
    if (await canLaunchUrl(uri)) launchUrl(uri);
  }

  Future<void> _openMaps(double lat, double lng, String label) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
      '&destination=$lat,$lng'
      '&travelmode=driving',
    );
    if (await canLaunchUrl(uri)) launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _shareLocation() async {
    final pos = _position;
    if (pos == null) return;
    Share.share(
      'I need help! My current location:\n'
      'https://www.google.com/maps?q=${pos.latitude},${pos.longitude}\n'
      'Lat: ${pos.latitude.toStringAsFixed(6)}, '
      'Lng: ${pos.longitude.toStringAsFixed(6)}',
    );
  }

  Future<bool> _confirm(
    String title,
    String body, {
    required String confirmLabel,
    Color confirmColor = _kRed,
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: _kCard,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: Text(title,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 17)),
            content: Text(body,
                style: const TextStyle(color: Color(0xFFAABBCC), fontSize: 14)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel', style: TextStyle(color: _kGrey)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: confirmColor, foregroundColor: Colors.white),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(confirmLabel),
              ),
            ],
          ),
        ) ??
        false;
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildQuickActions(),
            _buildTabBar(),
            Expanded(child: _buildTabContent()),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      decoration: BoxDecoration(
        color: _kCard,
        border: const Border(bottom: BorderSide(color: _kCardBorder)),
        boxShadow: [
          BoxShadow(
            color: _kRed.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: Colors.white, size: 18),
            ),
          ),
          const SizedBox(width: 14),
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _kRed.withValues(alpha: 0.18),
            ),
            child: const Icon(Icons.emergency_rounded, color: _kRed, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Emergency Assistance',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800)),
                Text(
                  widget.presetLocationName != null
                      ? 'Nearby ${widget.presetLocationName}'
                      : 'Nearby help & emergency services',
                  style: const TextStyle(color: _kGrey, fontSize: 12),
                ),
              ],
            ),
          ),
          if (_loading)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: _kRed),
            )
          else
            GestureDetector(
              onTap: _init,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.refresh_rounded, color: _kGrey, size: 18),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      color: const Color(0xFF10192B),
      child: Row(
        children: [
          _quickBtn(
            icon: Icons.local_police_rounded,
            label: 'Police',
            sub: '119',
            color: const Color(0xFF3B82F6),
            onTap: () => _callNumber(_kPoliceNum, 'Police (119)'),
          ),
          const SizedBox(width: 10),
          _quickBtn(
            icon: Icons.medical_services_rounded,
            label: 'Ambulance',
            sub: '110',
            color: _kRed,
            onTap: () => _callNumber(_kAmbulanceNum, 'Ambulance (110)'),
          ),
          const SizedBox(width: 10),
          _quickBtn(
            icon: Icons.share_location_rounded,
            label: 'Share',
            sub: 'Location',
            color: _kTeal,
            onTap: _shareLocation,
          ),
          const SizedBox(width: 10),
          _quickBtn(
            icon: Icons.shield_rounded,
            label: 'Tourist',
            sub: 'Police',
            color: _kOrange,
            onTap: () => _callNumber(_kTouristPoliceNum, 'Tourist Police'),
          ),
        ],
      ),
    );
  }

  Widget _quickBtn({
    required IconData icon,
    required String label,
    required String sub,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 5),
              Text(label,
                  style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.w700)),
              Text(sub,
                  style: const TextStyle(color: _kGrey, fontSize: 10)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      color: _kCard,
      child: TabBar(
        controller: _tabs,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        indicatorColor: _kRed,
        indicatorWeight: 2.5,
        labelColor: Colors.white,
        unselectedLabelColor: _kGrey,
        labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        tabs: [
          Tab(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.local_hospital_rounded, size: 15),
              const SizedBox(width: 5),
              Text('Hospitals (${_hospitals.length})'),
            ]),
          ),
          Tab(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.medication_rounded, size: 15),
              const SizedBox(width: 5),
              Text('Pharmacy (${_pharmacies.length})'),
            ]),
          ),
          Tab(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.local_police_rounded, size: 15),
              const SizedBox(width: 5),
              Text('Police (${_police.length})'),
            ]),
          ),
          const Tab(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.contact_phone_rounded, size: 15),
              SizedBox(width: 5),
              Text('Contacts'),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _buildTabContent() {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: _kRed),
            SizedBox(height: 16),
            Text('Finding nearby services…',
                style: TextStyle(color: _kGrey, fontSize: 14)),
          ],
        ),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.location_off_rounded, color: _kRed, size: 48),
              const SizedBox(height: 16),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _kGrey, fontSize: 14)),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                    backgroundColor: _kRed, foregroundColor: Colors.white),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Retry'),
                onPressed: _init,
              ),
            ],
          ),
        ),
      );
    }
    return TabBarView(
      controller: _tabs,
      children: [
        _buildList(_hospitals,  Icons.local_hospital_rounded,  const Color(0xFF3B82F6)),
        _buildList(_pharmacies, Icons.medication_rounded,       _kTeal),
        _buildList(_police,     Icons.local_police_rounded,    const Color(0xFF8B5CF6)),
        _buildContactsList(),
      ],
    );
  }

  Widget _buildContactsList() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _contactSectionHeader('National Emergency Lines'),
        ..._kEmergencyContacts.map(_buildContactCard),
        const SizedBox(height: 12),
        _contactSectionHeader('Tourist Police — Regional Units'),
        ..._kRegionalTouristPolice.map(_buildContactCard),
      ],
    );
  }

  Widget _contactSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Row(
        children: [
          Text(
            title.toUpperCase(),
            style: const TextStyle(
              color: _kGrey,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.9,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(child: Divider(color: _kCardBorder, height: 1)),
        ],
      ),
    );
  }

  Widget _buildContactCard(_EmContact c) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: _kCard,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: _kCardBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: () => _callNumber(c.number, c.name),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: c.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(c.icon, color: c.color, size: 17),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.name,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: c.color.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(c.tag,
                              style: TextStyle(
                                  color: c.color,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(width: 6),
                        Text(c.number,
                            style: const TextStyle(
                                color: _kGrey, fontSize: 12)),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: c.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border:
                      Border.all(color: c.color.withValues(alpha: 0.30)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.call_rounded, size: 13, color: c.color),
                    const SizedBox(width: 4),
                    Text('Call',
                        style: TextStyle(
                            color: c.color,
                            fontSize: 11,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildList(List<dynamic> places, IconData icon, Color color) {
    if (places.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color.withValues(alpha: 0.35), size: 48),
            const SizedBox(height: 12),
            const Text('No nearby results found.',
                style: TextStyle(color: _kGrey, fontSize: 14)),
            const SizedBox(height: 6),
            const Text('Try increasing the search radius.',
                style: TextStyle(color: Color(0xFF556677), fontSize: 12)),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: places.length,
      itemBuilder: (_, i) => _buildCard(places[i], icon, color),
    );
  }

  Widget _buildCard(Map<String, dynamic> place, IconData icon, Color accentColor) {
    final name       = place['name']        as String? ?? 'Unknown';
    final vicinity   = place['vicinity']    as String? ?? '';
    final distKm     = (place['distance_km'] as num?)?.toDouble() ?? 0.0;
    final openNow    = place['open_now']    as bool?;
    final rating     = (place['rating']     as num?)?.toDouble();
    final lat        = (place['lat']        as num?)?.toDouble() ?? 0.0;
    final lng        = (place['lng']        as num?)?.toDouble() ?? 0.0;
    final tukCost  = _estimateTukCost(distKm);
    final taxiCost = _estimateTaxiCost(distKm);
    final busCost  = _estimateBusCost(distKm);

    final estimatedMins = (distKm / 30 * 60).round().clamp(1, 999);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _kCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _kCardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // ── Top row ──────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: accentColor, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w700),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis),
                      if (vicinity.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(vicinity,
                            style: const TextStyle(color: _kGrey, fontSize: 12),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // ── Info chips ───────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Row(
              children: [
                _chip(
                  icon: Icons.route_rounded,
                  label: distKm < 1 ? '${(distKm * 1000).round()} m' : '${distKm.toStringAsFixed(1)} km',
                  color: accentColor,
                ),
                const SizedBox(width: 8),
                _chip(
                  icon: Icons.timer_outlined,
                  label: '~$estimatedMins min',
                  color: const Color(0xFF94A3B8),
                ),
                const SizedBox(width: 8),
                if (openNow != null)
                  _chip(
                    icon: openNow
                        ? Icons.check_circle_outline_rounded
                        : Icons.cancel_outlined,
                    label: openNow ? 'Open' : 'Closed',
                    color: openNow ? _kTeal : _kRed,
                  ),
                if (rating != null) ...[
                  const SizedBox(width: 8),
                  _chip(
                    icon: Icons.star_rounded,
                    label: rating.toStringAsFixed(1),
                    color: const Color(0xFFFBBF24),
                  ),
                ],
              ],
            ),
          ),

          // ── Transport cost row ───────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Row(
              children: [
                _transportChip(Icons.electric_rickshaw, 'Tuk', 'LKR ${tukCost.toInt()}'),
                const SizedBox(width: 8),
                _transportChip(Icons.local_taxi_rounded, 'Taxi', 'LKR ${taxiCost.toInt()}'),
                const SizedBox(width: 8),
                _transportChip(Icons.directions_bus_rounded, 'Bus', 'LKR ${busCost.toInt()}'),
              ],
            ),
          ),

          // ── Divider + Action buttons ─────────────────────────────────────
          const Divider(height: 1, color: _kCardBorder),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: _actionBtn(
                    icon: Icons.directions_rounded,
                    label: 'Directions',
                    color: _kBlue,
                    onTap: () => _openMaps(lat, lng, name),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _actionBtn(
                    icon: Icons.call_rounded,
                    label: 'Get Phone',
                    color: _kTeal,
                    onTap: () => _fetchAndCall(place),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip({required IconData icon, required String label, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  color: color, fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _transportChip(IconData icon, String mode, String cost) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF1A2540),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _kCardBorder),
        ),
        child: Column(
          children: [
            Icon(icon, size: 14, color: _kGrey),
            const SizedBox(height: 2),
            Text(mode,
                style: const TextStyle(color: _kGrey, fontSize: 10)),
            Text(cost,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  Widget _actionBtn({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.30)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    color: color,
                    fontSize: 12,
                    fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }

  Future<void> _fetchAndCall(Map<String, dynamic> place) async {
    final placeId = place['place_id'] as String?;
    if (placeId == null) return;

    // Show loading snackbar
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Fetching contact number…'),
        duration: Duration(seconds: 3),
        backgroundColor: Color(0xFF1C2340),
      ),
    );

    try {
      final details = await ApiService.getPlaceDetails(placeId);
      final phone = details['phone_number'] as String?;
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      if (phone == null || phone.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No phone number listed for this place.'),
            backgroundColor: Color(0xFF7B1C1C),
          ),
        );
        return;
      }
      await _callNumber(phone, place['name'] as String? ?? 'this place');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not retrieve phone number.'),
          backgroundColor: Color(0xFF7B1C1C),
        ),
      );
    }
  }
}
