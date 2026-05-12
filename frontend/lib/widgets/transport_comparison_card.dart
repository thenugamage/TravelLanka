import 'package:flutter/material.dart';
import '../services/api_service.dart';

/// Expandable card that compares bus / train / private / ridehail prices
/// for a given travel leg. Lazy-loads on first expansion.
class TransportComparisonCard extends StatefulWidget {
  final String fromPlace;
  final String toPlace;

  /// The transport mode already chosen in the itinerary (e.g. "bus").
  final String? currentMode;

  const TransportComparisonCard({
    super.key,
    required this.fromPlace,
    required this.toPlace,
    this.currentMode,
  });

  @override
  State<TransportComparisonCard> createState() =>
      _TransportComparisonCardState();
}

class _TransportComparisonCardState extends State<TransportComparisonCard> {
  bool _expanded = false;
  bool _loading = false;
  String? _error;
  Map<String, dynamic>? _data;

  Future<void> _toggle() async {
    if (_data != null || _error != null) {
      // Already fetched — just collapse/expand.
      setState(() => _expanded = !_expanded);
      return;
    }
    setState(() {
      _expanded = true;
      _loading = true;
      _error = null;
    });
    try {
      final result = await ApiService.getTransportComparison(
        fromName: widget.fromPlace,
        toName: widget.toPlace,
      );
      if (mounted) setState(() { _data = result; _loading = false; });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _error = 'Could not load comparison.'; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Trigger row ───────────────────────────────────────────────────
        GestureDetector(
          onTap: _toggle,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFF0E1320),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: const Color(0xFF2176FF).withValues(alpha: 0.28),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.compare_arrows_rounded,
                    color: Color(0xFF33A1FD), size: 13),
                const SizedBox(width: 6),
                const Text(
                  'Compare transport options',
                  style: TextStyle(
                    color: Color(0xFF33A1FD),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                if (_loading)
                  const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(
                        strokeWidth: 1.5, color: Color(0xFF33A1FD)),
                  )
                else
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: const Color(0xFF33A1FD),
                    size: 15,
                  ),
              ],
            ),
          ),
        ),

        // ── Expanded content ──────────────────────────────────────────────
        if (_expanded && !_loading) ...[
          const SizedBox(height: 6),
          if (_error != null) _buildError(),
          if (_data != null) _buildComparison(),
        ],
      ],
    );
  }

  Widget _buildError() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          _error!,
          style: const TextStyle(color: Color(0xFF888888), fontSize: 11),
        ),
      );

  Widget _buildComparison() {
    final options = (_data!['options'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    final distKm = (_data!['distance_km'] as num?)?.toDouble();

    if (options.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 4),
        child: Text('No options available.',
            style: TextStyle(color: Color(0xFF888888), fontSize: 11)),
      );
    }

    // Identify cheapest and fastest
    final cheapest = options.reduce((a, b) =>
        (a['cost_lkr'] as num) <= (b['cost_lkr'] as num) ? a : b);
    final fastest = options.reduce((a, b) =>
        (a['duration_hours'] as num) <= (b['duration_hours'] as num) ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (distKm != null)
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 6),
            child: Builder(builder: (context) {
              final roadKm = (_data!['road_distance_km'] as num?)?.toDouble();
              if (roadKm != null) {
                return Text(
                  '${roadKm.toStringAsFixed(0)} km road  •  '
                  '${distKm.toStringAsFixed(0)} km straight-line',
                  style: const TextStyle(color: Color(0xFF555566), fontSize: 9),
                );
              }
              return Text(
                '~${distKm.toStringAsFixed(0)} km straight-line  •  '
                '~${(distKm * 1.3).toStringAsFixed(0)} km road (est.)',
                style: const TextStyle(color: Color(0xFF444444), fontSize: 9),
              );
            }),
          ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: options
                .map((opt) => _buildOptionCard(
                      opt,
                      isCheapest: opt == cheapest,
                      isFastest: opt == fastest,
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          '* Estimated fares — for planning only. Actual prices may vary.',
          style: TextStyle(color: Color(0xFF3A3A4A), fontSize: 9),
        ),
      ],
    );
  }

  Widget _buildOptionCard(
    Map<String, dynamic> opt, {
    bool isCheapest = false,
    bool isFastest = false,
  }) {
    final type = (opt['transport_type'] as String? ?? '').toLowerCase();
    final name = opt['display_name'] as String? ?? type;
    final cost = (opt['cost_lkr'] as num?)?.toDouble() ?? 0;
    final hours = (opt['duration_hours'] as num?)?.toDouble() ?? 0;
    final isDbRoute = opt['is_db_route'] as bool? ?? false;

    final currentMode = (widget.currentMode ?? '').toLowerCase();
    final isSelected = type == currentMode ||
        (type == 'tuk_tuk' && currentMode == 'tuk') ||
        (type == 'tuk' && currentMode == 'tuk_tuk');

    final mins = (hours * 60).round();
    final durLabel =
        mins < 60 ? '${mins}min' : '${hours.toStringAsFixed(1)}h';

    final accentColor = _modeColor(type);
    final borderColor =
        isSelected ? const Color(0xFF2176FF) : const Color(0xFF1E2240);

    return Container(
      width: 108,
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isSelected
            ? const Color(0xFF1A2035)
            : const Color(0xFF0E1320),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Mode icon + badges row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(_modeIcon(type), color: accentColor, size: 14),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (isCheapest && isFastest) _badge('Best', const Color(0xFFFFD700)),
                  if (isCheapest && !isFastest) _badge('Cheapest', const Color(0xFF40C9A2)),
                  if (isFastest && !isCheapest) _badge('Fastest', const Color(0xFF33A1FD)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          // Mode name
          Text(
            name,
            style: TextStyle(
              color: accentColor,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          // Price (prominent)
          Text(
            'LKR ${_fmt(cost)}',
            style: const TextStyle(
              color: Color(0xFFFDFFFC),
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          // Duration
          Text(
            durLabel,
            style: const TextStyle(color: Color(0xFF777777), fontSize: 10),
          ),
          const SizedBox(height: 5),
          // Status badge
          if (isSelected)
            _statusRow(Icons.check_circle_outline,
                const Color(0xFF2176FF), 'In trip')
          else if (isDbRoute)
            _statusRow(Icons.verified_outlined,
                const Color(0xFF40C9A2), 'Verified')
          else
            const Text('Estimated',
                style: TextStyle(color: Color(0xFF3A3A4A), fontSize: 9)),
        ],
      ),
    );
  }

  Widget _badge(String label, Color color) => Container(
        margin: const EdgeInsets.only(bottom: 2),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: color.withValues(alpha: 0.5), width: 0.6),
        ),
        child: Text(
          label,
          style: TextStyle(
              color: color, fontSize: 8, fontWeight: FontWeight.w700),
        ),
      );

  Widget _statusRow(IconData icon, Color color, String label) => Row(
        children: [
          Icon(icon, color: color, size: 10),
          const SizedBox(width: 3),
          Text(label,
              style: TextStyle(
                  color: color, fontSize: 9, fontWeight: FontWeight.w600)),
        ],
      );

  IconData _modeIcon(String type) {
    switch (type) {
      case 'bus':
        return Icons.directions_bus_outlined;
      case 'train':
        return Icons.train_outlined;
      case 'tuk':
      case 'tuk_tuk':
        return Icons.electric_rickshaw_outlined;
      case 'ridehail':
        return Icons.local_taxi_outlined;
      case 'private':
      case 'private transfer':
        return Icons.directions_car_outlined;
      default:
        return Icons.directions_outlined;
    }
  }

  Color _modeColor(String type) {
    switch (type) {
      case 'bus':
        return const Color(0xFF33A1FD);
      case 'train':
        return const Color(0xFFFFD700);
      case 'tuk':
      case 'tuk_tuk':
        return const Color(0xFFFF6B35);
      case 'ridehail':
        return const Color(0xFF9B59B6);
      case 'private':
      case 'private transfer':
        return const Color(0xFF40C9A2);
      default:
        return const Color(0xFF888888);
    }
  }

  String _fmt(double v) => v
      .toStringAsFixed(0)
      .replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (m) => '${m[1]},',
      );
}
