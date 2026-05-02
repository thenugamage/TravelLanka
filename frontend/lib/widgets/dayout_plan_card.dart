import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

class DayOutPlanCard extends StatefulWidget {
  final Map<String, dynamic> data;
  const DayOutPlanCard({super.key, required this.data});

  @override
  State<DayOutPlanCard> createState() => _DayOutPlanCardState();
}

class _DayOutPlanCardState extends State<DayOutPlanCard> {
  bool _scheduleExpanded = true;
  bool _tipsExpanded = false;

  static const _amber = Color(0xFFFF8C42);
  static const _amberDim = Color(0xFFFF8C42);
  static const _teal = Color(0xFF40C9A2);
  static const _surface = Color(0xFF1A2035);
  static const _bg = Color(0xFF0E1320);

  @override
  Widget build(BuildContext context) {
    final destination = widget.data['destination'] as String? ?? '';
    final tagline = widget.data['tagline'] as String? ?? '';
    final travelInfo = widget.data['travel_info'] as String? ?? '';
    final travelDuration = widget.data['travel_duration_str'] as String? ?? '';
    final travelCost = (widget.data['travel_cost_per_person_lkr'] as num?)?.toDouble() ?? 0;
    final schedule = widget.data['schedule'] as List? ?? [];
    final foodSpots = widget.data['food_spots'] as List? ?? [];
    final highlights = widget.data['highlights'] as List? ?? [];
    final tips = widget.data['tips'] as List? ?? [];
    final entryFees = (widget.data['entry_fees_per_person_lkr'] as num?)?.toDouble() ?? 0;
    final foodBudget = (widget.data['food_budget_per_person_lkr'] as num?)?.toDouble() ?? 0;
    final total = (widget.data['total_per_person_lkr'] as num?)?.toDouble() ?? 0;
    final bestFor = widget.data['best_for'] as String? ?? '';
    final weatherNote = widget.data['weather_note'] as String?;

    return Container(
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _amber.withValues(alpha: 0.45), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(destination, tagline, total, bestFor),
          _buildQuickStats(travelDuration, travelCost, entryFees, foodBudget),
          if (travelInfo.isNotEmpty) _buildTravelSection(travelInfo),
          if (highlights.isNotEmpty) _buildHighlights(highlights),
          _buildScheduleSection(schedule),
          if (foodSpots.isNotEmpty) _buildFoodSection(foodSpots),
          if (tips.isNotEmpty) _buildTipsSection(tips),
          if (weatherNote != null && weatherNote.isNotEmpty)
            _buildWeatherNote(weatherNote),
          _buildCostBreakdown(travelCost, entryFees, foodBudget, total),
          _buildShareButton(destination, tagline, schedule, total),
        ],
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────────────────

  Widget _buildHeader(
      String destination, String tagline, double total, String bestFor) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _amber.withValues(alpha: 0.18),
            _amber.withValues(alpha: 0.04),
          ],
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: _amber.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _amber.withValues(alpha: 0.5)),
                ),
                child: const Text(
                  'DAY OUT PLAN',
                  style: TextStyle(
                    color: _amber,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              const Spacer(),
              Icon(Icons.wb_sunny_outlined, color: _amber.withValues(alpha: 0.7), size: 18),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            destination,
            style: const TextStyle(
              color: Color(0xFFFDFFFC),
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          if (tagline.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              tagline,
              style: TextStyle(
                color: _amber.withValues(alpha: 0.85),
                fontSize: 13,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
          if (bestFor.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Best for: $bestFor',
              style: const TextStyle(color: Color(0xFF888888), fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  // ── Quick stats row ───────────────────────────────────────────────────────

  Widget _buildQuickStats(
      String travelDuration, double travelCost, double entryFees, double food) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
      child: Row(
        children: [
          _statChip(Icons.directions_bus_outlined, travelDuration.isEmpty ? 'No travel' : travelDuration, _amber),
          const SizedBox(width: 8),
          _statChip(Icons.confirmation_number_outlined, 'Entry LKR ${entryFees.toStringAsFixed(0)}', _teal),
          const SizedBox(width: 8),
          _statChip(Icons.restaurant_outlined, 'Food LKR ${food.toStringAsFixed(0)}', const Color(0xFF33A1FD)),
        ],
      ),
    );
  }

  Widget _statChip(IconData icon, String label, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 13),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w600),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Travel section ────────────────────────────────────────────────────────

  Widget _buildTravelSection(String travelInfo) {
    return _section(
      icon: Icons.directions_outlined,
      iconColor: _amber,
      title: 'Getting There',
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _amber.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _amber.withValues(alpha: 0.2)),
        ),
        child: Text(
          travelInfo,
          style: const TextStyle(
            color: Color(0xFFCCCCCC),
            fontSize: 12.5,
            height: 1.6,
          ),
        ),
      ),
    );
  }

  // ── Highlights ────────────────────────────────────────────────────────────

  Widget _buildHighlights(List highlights) {
    return _section(
      icon: Icons.star_border_rounded,
      iconColor: _amber,
      title: 'Highlights',
      child: Column(
        children: highlights.map((h) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 5),
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _amber.withValues(alpha: 0.8),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    h.toString(),
                    style: const TextStyle(
                      color: Color(0xFFCCCCCC),
                      fontSize: 12.5,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // ── Schedule section ──────────────────────────────────────────────────────

  Widget _buildScheduleSection(List schedule) {
    return _section(
      icon: Icons.schedule_outlined,
      iconColor: _teal,
      title: 'Day Schedule',
      trailing: GestureDetector(
        onTap: () => setState(() => _scheduleExpanded = !_scheduleExpanded),
        child: Icon(
          _scheduleExpanded ? Icons.expand_less : Icons.expand_more,
          color: const Color(0xFF888888),
          size: 20,
        ),
      ),
      child: _scheduleExpanded
          ? Column(
              children: schedule.asMap().entries.map((entry) {
                final i = entry.key;
                final slot = entry.value as Map<String, dynamic>? ?? {};
                return _buildTimeSlot(slot, i == schedule.length - 1);
              }).toList(),
            )
          : const SizedBox.shrink(),
    );
  }

  Widget _buildTimeSlot(Map<String, dynamic> slot, bool isLast) {
    final time = slot['time'] as String? ?? '';
    final activity = slot['activity'] as String? ?? '';
    final location = slot['location'] as String?;
    final duration = slot['duration'] as String? ?? '';
    final costLkr = (slot['cost_lkr'] as num?)?.toDouble();
    final notes = slot['notes'] as String?;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Timeline column
          SizedBox(
            width: 52,
            child: Column(
              children: [
                Text(
                  time,
                  style: const TextStyle(
                    color: _teal,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Container(width: 1.5, color: _teal.withValues(alpha: 0.3)),
                if (isLast) const SizedBox(height: 8),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // Content
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _teal.withValues(alpha: 0.15),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            activity,
                            style: const TextStyle(
                              color: Color(0xFFFDFFFC),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (costLkr != null && costLkr > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: _amber.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              'LKR ${costLkr.toStringAsFixed(0)}',
                              style: const TextStyle(
                                  color: _amber,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                      ],
                    ),
                    if (location != null && location.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(Icons.place_outlined,
                              size: 11,
                              color: const Color(0xFF888888).withValues(alpha: 0.8)),
                          const SizedBox(width: 3),
                          Text(
                            location,
                            style: const TextStyle(
                                color: Color(0xFF888888), fontSize: 11),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 3),
                    Text(
                      duration,
                      style: TextStyle(
                          color: _teal.withValues(alpha: 0.7), fontSize: 11),
                    ),
                    if (notes != null && notes.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        notes,
                        style: const TextStyle(
                          color: Color(0xFF888888),
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Food section ──────────────────────────────────────────────────────────

  Widget _buildFoodSection(List foodSpots) {
    return _section(
      icon: Icons.restaurant_menu_outlined,
      iconColor: const Color(0xFFFF6B6B),
      title: 'Where to Eat',
      child: Column(
        children: foodSpots.map((spot) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('•',
                    style: TextStyle(
                        color: Color(0xFFFF6B6B),
                        fontSize: 14,
                        fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    spot.toString(),
                    style: const TextStyle(
                        color: Color(0xFFCCCCCC), fontSize: 12.5, height: 1.5),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // ── Tips section ──────────────────────────────────────────────────────────

  Widget _buildTipsSection(List tips) {
    return _section(
      icon: Icons.lightbulb_outline,
      iconColor: const Color(0xFF33A1FD),
      title: 'Practical Tips',
      trailing: GestureDetector(
        onTap: () => setState(() => _tipsExpanded = !_tipsExpanded),
        child: Icon(
          _tipsExpanded ? Icons.expand_less : Icons.expand_more,
          color: const Color(0xFF888888),
          size: 20,
        ),
      ),
      child: _tipsExpanded
          ? Column(
              children: tips.map((tip) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.check_circle_outline,
                          size: 14, color: Color(0xFF33A1FD)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tip.toString(),
                          style: const TextStyle(
                              color: Color(0xFFCCCCCC),
                              fontSize: 12.5,
                              height: 1.5),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            )
          : const SizedBox.shrink(),
    );
  }

  // ── Weather note ──────────────────────────────────────────────────────────

  Widget _buildWeatherNote(String note) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFF33A1FD).withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: const Color(0xFF33A1FD).withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            const Icon(Icons.cloud_outlined,
                color: Color(0xFF33A1FD), size: 14),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                note,
                style: const TextStyle(
                    color: Color(0xFF888888), fontSize: 11.5, height: 1.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Cost breakdown ────────────────────────────────────────────────────────

  Widget _buildCostBreakdown(
      double travel, double entry, double food, double total) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _amber.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _amber.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Cost per person',
              style: TextStyle(
                color: Color(0xFFCCCCCC),
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 10),
            _costRow('Transport', travel, Icons.directions_bus_outlined),
            const SizedBox(height: 6),
            _costRow('Entry fees', entry, Icons.confirmation_number_outlined),
            const SizedBox(height: 6),
            _costRow('Food', food, Icons.restaurant_outlined),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Divider(color: Color(0xFF2A3050), height: 1),
            ),
            Row(
              children: [
                const Text(
                  'Total',
                  style: TextStyle(
                    color: Color(0xFFFDFFFC),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                Text(
                  'LKR ${total.toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: _amber,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _costRow(String label, double amount, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 13, color: const Color(0xFF888888)),
        const SizedBox(width: 6),
        Text(label,
            style: const TextStyle(color: Color(0xFF888888), fontSize: 12)),
        const Spacer(),
        Text(
          'LKR ${amount.toStringAsFixed(0)}',
          style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 12),
        ),
      ],
    );
  }

  // ── Share button ──────────────────────────────────────────────────────────

  Widget _buildShareButton(
      String destination, String tagline, List schedule, double total) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
      child: GestureDetector(
        onTap: () => _share(destination, tagline, schedule, total),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: _amber.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _amber.withValues(alpha: 0.35)),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.share_outlined, color: _amber, size: 16),
              SizedBox(width: 8),
              Text(
                'Share Day Out Plan',
                style: TextStyle(
                  color: _amber,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _share(
      String destination, String tagline, List schedule, double total) {
    final buf = StringBuffer();
    buf.writeln('My Day Out Plan — $destination');
    if (tagline.isNotEmpty) buf.writeln(tagline);
    buf.writeln();
    buf.writeln('Schedule:');
    for (final slot in schedule) {
      final s = slot as Map<String, dynamic>? ?? {};
      buf.writeln('  ${s['time'] ?? ''} — ${s['activity'] ?? ''}');
    }
    buf.writeln();
    buf.writeln('Estimated cost: LKR ${total.toStringAsFixed(0)} per person');
    buf.writeln('Planned with TravelLanka');
    Share.share(buf.toString(), subject: 'My Day Out Plan — $destination');
  }

  // ── Shared section wrapper ────────────────────────────────────────────────

  Widget _section({
    required IconData icon,
    required Color iconColor,
    required String title,
    required Widget child,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: iconColor, size: 15),
              const SizedBox(width: 6),
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFFCCCCCC),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
              if (trailing != null) ...[
                const Spacer(),
                trailing,
              ],
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
