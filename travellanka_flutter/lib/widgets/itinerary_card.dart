import 'package:flutter/material.dart';

class ItineraryCard extends StatefulWidget {
  final Map<String, dynamic> data;
  const ItineraryCard({super.key, required this.data});

  @override
  State<ItineraryCard> createState() => _ItineraryCardState();
}

class _ItineraryCardState extends State<ItineraryCard> {
  int _selectedDay = 0;
  bool _showBreakdown = false;

  // Build a lookup: (fromBase, toBase) → ItineraryLeg map
  Map<String, Map<String, dynamic>> _buildLegLookup(List legs) {
    final lookup = <String, Map<String, dynamic>>{};
    for (final leg in legs) {
      final l = leg as Map<String, dynamic>;
      final key = '${l['from_place']}|${l['to_place']}';
      lookup[key] = l;
    }
    return lookup;
  }

  @override
  Widget build(BuildContext context) {
    final days = widget.data['days'] as List? ?? [];
    final legs = widget.data['legs'] as List? ?? [];
    final totalCost = (widget.data['total_cost_lkr'] as num?)?.toDouble() ?? 0;
    final remaining = (widget.data['remaining_budget_lkr'] as num?)?.toDouble() ?? 0;
    final budget = totalCost + remaining;
    final breakdown = widget.data['cost_breakdown'] as Map<String, dynamic>?;
    final feedback = widget.data['feedback'] as String?;
    final isOver = remaining < 0;
    final legLookup = _buildLegLookup(legs);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1A2035),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isOver
              ? Colors.red.withValues(alpha: 0.5)
              : const Color(0xFF2176FF).withValues(alpha: 0.4),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(totalCost, budget, remaining, isOver, days.length),
          if (days.isNotEmpty) ...[
            _buildDayTabs(days),
            _buildDayContent(days, legLookup),
          ],
          if (breakdown != null) _buildCostBreakdown(breakdown),
          if (feedback != null && feedback.isNotEmpty) _buildFeedback(feedback),
        ],
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────────────────

  Widget _buildHeader(
      double total, double budget, double remaining, bool isOver, int numDays) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isOver
              ? [const Color(0xFF3A1A1A), const Color(0xFF2A1515)]
              : [const Color(0xFF1A2A40), const Color(0xFF152235)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.map_outlined, color: Color(0xFF33A1FD), size: 18),
              const SizedBox(width: 8),
              Text(
                '$numDays-Day Sri Lanka Itinerary',
                style: const TextStyle(
                  color: Color(0xFFFDFFFC),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              _statusBadge(isOver),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: isOver ? 1.0 : (total / budget).clamp(0.0, 1.0),
              backgroundColor: const Color(0xFF2176FF).withValues(alpha: 0.18),
              valueColor: AlwaysStoppedAnimation<Color>(
                isOver ? Colors.redAccent : const Color(0xFF40C9A2),
              ),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total: LKR ${_fmt(total)}',
                style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 12),
              ),
              Text(
                isOver
                    ? 'Over by LKR ${_fmt(remaining.abs())}'
                    : 'Remaining: LKR ${_fmt(remaining)}',
                style: TextStyle(
                  color: isOver ? Colors.redAccent : const Color(0xFF40C9A2),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusBadge(bool isOver) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isOver
            ? Colors.red.withValues(alpha: 0.15)
            : const Color(0xFF40C9A2).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isOver ? Colors.redAccent : const Color(0xFF40C9A2),
          width: 0.8,
        ),
      ),
      child: Text(
        isOver ? 'Over Budget' : 'Within Budget',
        style: TextStyle(
          color: isOver ? Colors.redAccent : const Color(0xFF40C9A2),
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  // ── Day tabs ──────────────────────────────────────────────────────────────

  Widget _buildDayTabs(List days) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      child: Row(
        children: List.generate(days.length, (i) {
          final day = days[i] as Map<String, dynamic>;
          final selected = _selectedDay == i;
          return GestureDetector(
            onTap: () => setState(() => _selectedDay = i),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                gradient: selected
                    ? const LinearGradient(
                        colors: [Color(0xFF2176FF), Color(0xFF33A1FD)],
                      )
                    : null,
                color: selected
                    ? null
                    : const Color(0xFF2176FF).withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected
                      ? Colors.transparent
                      : const Color(0xFF2176FF).withValues(alpha: 0.3),
                ),
              ),
              child: Text(
                'Day ${day['day']}',
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xFFCCCCCC),
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ── Day content ───────────────────────────────────────────────────────────

  Widget _buildDayContent(List days, Map<String, Map<String, dynamic>> legLookup) {
    final day = days[_selectedDay] as Map<String, dynamic>;
    final base = day['base'] as String? ?? '';
    final hotel = day['hotel'] as Map<String, dynamic>?;
    final morning = day['morning'] as List? ?? [];
    final afternoon = day['afternoon'] as List? ?? [];
    final evening = day['evening'] as String? ?? '';
    final dayCost = (day['day_cost_lkr'] as num?)?.toDouble() ?? 0;

    // Find the incoming travel leg for this day (from previous day's base)
    Map<String, dynamic>? incomingLeg;
    if (_selectedDay > 0) {
      final prevBase = (days[_selectedDay - 1] as Map<String, dynamic>)['base'] as String? ?? '';
      incomingLeg = legLookup['$prevBase|$base'];
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (incomingLeg != null) ...[
            _buildTravelLeg(incomingLeg),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              const Icon(Icons.location_on, color: Color(0xFF33A1FD), size: 15),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  base,
                  style: const TextStyle(
                    color: Color(0xFFFDFFFC),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                'LKR ${_fmt(dayCost)}',
                style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (hotel != null)
            _detailRow(
              Icons.hotel,
              const Color(0xFFA3F7B5),
              hotel['name'] as String? ?? 'Hotel',
              hotel['price_per_night_lkr'] != null
                  ? 'LKR ${_fmt((hotel['price_per_night_lkr'] as num).toDouble())}/night'
                  : null,
            ),
          if (morning.isNotEmpty) ...[
            _timeLabel('🌅  Morning'),
            ...morning.map((a) => _detailRow(
                  Icons.attractions,
                  const Color(0xFF33A1FD),
                  (a as Map<String, dynamic>)['name'] as String? ?? '',
                  null,
                )),
          ],
          if (afternoon.isNotEmpty) ...[
            _timeLabel('☀️  Afternoon'),
            ...afternoon.map((a) => _detailRow(
                  Icons.attractions,
                  const Color(0xFF33A1FD),
                  (a as Map<String, dynamic>)['name'] as String? ?? '',
                  null,
                )),
          ],
          if (evening.isNotEmpty) ...[
            _timeLabel('🌙  Evening'),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 2),
              child: Text(
                evening,
                style: const TextStyle(
                    color: Color(0xFFCCCCCC), fontSize: 12, height: 1.4),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTravelLeg(Map<String, dynamic> leg) {
    final from = leg['from_place'] as String? ?? '';
    final to = leg['to_place'] as String? ?? '';
    final type = (leg['transport_type'] as String? ?? 'bus').toLowerCase();
    final hours = (leg['duration_hours'] as num?)?.toDouble() ?? 0;
    final cost = (leg['cost_lkr'] as num?)?.toDouble() ?? 0;

    final icon = type.contains('train')
        ? Icons.train_outlined
        : type.contains('tuk')
            ? Icons.electric_rickshaw_outlined
            : Icons.directions_bus_outlined;

    final mins = (hours * 60).round();
    final durLabel = mins < 60 ? '${mins}min' : '${hours.toStringAsFixed(1)}h';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xFF0E1320),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: const Color(0xFF33A1FD).withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF33A1FD), size: 14),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '$from → $to',
              style: const TextStyle(
                  color: Color(0xFFCCCCCC),
                  fontSize: 11,
                  fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$durLabel  •  LKR ${_fmt(cost)}',
            style: const TextStyle(color: Color(0xFF888888), fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _timeLabel(String label) => Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 3),
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFF40C9A2),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      );

  Widget _detailRow(
      IconData icon, Color color, String label, String? sublabel) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 13),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        color: Color(0xFFE6E6E6), fontSize: 12)),
                if (sublabel != null)
                  Text(sublabel,
                      style: const TextStyle(
                          color: Color(0xFF40C9A2), fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Cost breakdown ────────────────────────────────────────────────────────

  Widget _buildCostBreakdown(Map<String, dynamic> bd) {
    return GestureDetector(
      onTap: () => setState(() => _showBreakdown = !_showBreakdown),
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 4, 14, 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF2176FF).withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(Icons.bar_chart,
                    color: Color(0xFF33A1FD), size: 14),
                const SizedBox(width: 6),
                const Text('Cost Breakdown',
                    style: TextStyle(
                        color: Color(0xFFCCCCCC),
                        fontSize: 12,
                        fontWeight: FontWeight.w600)),
                const Spacer(),
                Icon(
                  _showBreakdown
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  color: const Color(0xFF33A1FD),
                  size: 16,
                ),
              ],
            ),
            if (_showBreakdown) ...[
              const SizedBox(height: 10),
              _bdRow('🏨  Hotels', bd['hotel_lkr']),
              _bdRow('🍽️  Food', bd['food_lkr']),
              _bdRow('🎭  Activities', bd['activities_lkr']),
              _bdRow('🚌  Transport', bd['transport_lkr']),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bdRow(String label, dynamic value) {
    final amt = (value as num?)?.toDouble() ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style:
                  const TextStyle(color: Color(0xFFCCCCCC), fontSize: 12)),
          Text('LKR ${_fmt(amt)}',
              style: const TextStyle(
                  color: Color(0xFFFDFFFC),
                  fontSize: 12,
                  fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  // ── Feedback ──────────────────────────────────────────────────────────────

  Widget _buildFeedback(String text) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF40C9A2).withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border:
            Border.all(color: const Color(0xFF40C9A2).withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.lightbulb_outline,
              color: Color(0xFF40C9A2), size: 13),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    color: Color(0xFFCCCCCC), fontSize: 12, height: 1.4)),
          ),
        ],
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  String _fmt(double v) => v
      .toStringAsFixed(0)
      .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
}
