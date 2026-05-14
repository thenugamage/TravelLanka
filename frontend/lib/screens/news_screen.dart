import 'package:flutter/material.dart';

class NewsScreen extends StatelessWidget {
  const NewsScreen({super.key});

  static const _items = <_NewsItem>[
    _NewsItem(
      category: 'Weather Alert',
      title: 'Heavy Rainfall Warning — South & West Provinces',
      body:
          'The Meteorological Department has issued a heavy rain advisory for Galle, Matara, and Colombo districts. '
          'Travellers are advised to exercise caution on hilly and coastal roads.',
      timestamp: '8 May 2026',
      icon: Icons.thunderstorm_outlined,
      color: Color(0xFFFFBE0B),
      isAlert: true,
    ),
    _NewsItem(
      category: 'Fuel Prices',
      title: 'Current Fuel Prices (Ceylon Petroleum)',
      body: 'Petrol 92 Octane: LKR 317/L\n'
          'Petrol 95 Octane: LKR 368/L\n'
          'Auto Diesel: LKR 293/L\n'
          'Super Diesel: LKR 340/L\n'
          'Kerosene: LKR 199/L',
      timestamp: '7 May 2026',
      icon: Icons.local_gas_station_outlined,
      color: Color(0xFFFF8C42),
      isAlert: false,
    ),
    _NewsItem(
      category: 'Event',
      title: 'Vesak Festival — Public Holiday 12 May',
      body:
          'Vesak Poya Day falls on 12 May 2026. Government offices, banks, and many shops will be closed. '
          'Temples across the island will be illuminated with lanterns and pandals. Alcohol sales are restricted nationwide.',
      timestamp: '5 May 2026',
      icon: Icons.celebration_outlined,
      color: Color(0xFFE040FB),
      isAlert: false,
    ),
    _NewsItem(
      category: 'Travel Advisory',
      title: 'Sigiriya Fortress Entry Timings Updated',
      body:
          'Entry to Sigiriya Rock Fortress is now restricted to 7:00 AM – 5:00 PM. '
          'Visitors are advised to book tickets online in advance to avoid queues at peak times.',
      timestamp: '2 May 2026',
      icon: Icons.castle_outlined,
      color: Color(0xFF33A1FD),
      isAlert: false,
    ),
    _NewsItem(
      category: 'Infrastructure',
      title: 'New Expressway Extension: Colombo–Kurunegala Open',
      body:
          'The Central Expressway Phase 2 (Meerigama to Kurunegala) is now open to traffic, '
          'reducing travel time from Colombo toward Kandy by approximately 45 minutes.',
      timestamp: '1 May 2026',
      icon: Icons.route_outlined,
      color: Color(0xFF40C9A2),
      isAlert: false,
    ),
    _NewsItem(
      category: 'Tourism News',
      title: 'Yala National Park Block 1 Reopens',
      body:
          'Yala National Park Block 1 has reopened to visitors after the dry season maintenance closure. '
          'Leopard and elephant sightings have been frequently reported near Palatupana. Advance bookings are strongly recommended.',
      timestamp: '28 Apr 2026',
      icon: Icons.forest_outlined,
      color: Color(0xFFA3F7B5),
      isAlert: false,
    ),
  ];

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
        title: const Text(
          'Tourism News & Alerts',
          style: TextStyle(
              color: Color(0xFFFDFFFC),
              fontSize: 16,
              fontWeight: FontWeight.w700),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
              height: 1,
              color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
        ),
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
          ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
            itemCount: _items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, i) => _buildCard(_items[i]),
          ),
        ],
      ),
    );
  }

  Widget _buildCard(_NewsItem item) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1A2035),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: item.isAlert
              ? const Color(0xFFFFBE0B).withValues(alpha: 0.55)
              : item.color.withValues(alpha: 0.25),
          width: item.isAlert ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: item.color.withValues(alpha: 0.15),
                  ),
                  child: Icon(item.icon, color: item.color, size: 15),
                ),
                const SizedBox(width: 10),
                _badge(item.category, item.color),
                if (item.isAlert) ...[
                  const SizedBox(width: 6),
                  _alertBadge(),
                ],
                const Spacer(),
                Text(
                  item.timestamp,
                  style: const TextStyle(color: Color(0xFF666666), fontSize: 10),
                ),
              ],
            ),
          ),
          Container(height: 1, color: const Color(0xFF2A3350)),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                    color: Color(0xFFFDFFFC),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  item.body,
                  style: const TextStyle(
                    color: Color(0xFFCCCCCC),
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _badge(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3),
      ),
    );
  }

  Widget _alertBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFFBE0B).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
            color: const Color(0xFFFFBE0B).withValues(alpha: 0.5)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.warning_amber_rounded,
              color: Color(0xFFFFBE0B), size: 10),
          SizedBox(width: 3),
          Text('ALERT',
              style: TextStyle(
                  color: Color(0xFFFFBE0B),
                  fontSize: 9,
                  fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _NewsItem {
  final String category;
  final String title;
  final String body;
  final String timestamp;
  final IconData icon;
  final Color color;
  final bool isAlert;

  const _NewsItem({
    required this.category,
    required this.title,
    required this.body,
    required this.timestamp,
    required this.icon,
    required this.color,
    required this.isAlert,
  });
}
