import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../screens/emergency_screen.dart';
import '../screens/itinerary_map_screen.dart';
import '../services/api_service.dart';
import 'transport_comparison_card.dart';

class ItineraryCard extends StatefulWidget {
  final Map<String, dynamic> data;
  final bool isReplan;
  final double? costDelta;
  const ItineraryCard({super.key, required this.data, this.isReplan = false, this.costDelta});

  @override
  State<ItineraryCard> createState() => _ItineraryCardState();

  // ── Static share helpers (callable from outside) ───────────────────────────

  /// Builds the full plain-text representation of an itinerary for sharing.
  static String buildShareText(Map<String, dynamic> data) {
    final days = data['days'] as List? ?? [];
    final legs = data['legs'] as List? ?? [];
    final returnLeg = data['return_leg'] as Map<String, dynamic>?;
    final total = (data['total_cost_lkr'] as num?)?.toDouble() ?? 0;
    final remaining = (data['remaining_budget_lkr'] as num?)?.toDouble() ?? 0;
    final budget = total + remaining;
    final pct = budget > 0 ? ((total / budget) * 100).round() : 0;
    final breakdown = data['cost_breakdown'] as Map<String, dynamic>?;

    final legLookup = <String, Map<String, dynamic>>{};
    for (final leg in legs) {
      final l = leg as Map<String, dynamic>;
      legLookup['${l['from_place']}|${l['to_place']}'] = l;
    }

    final buf = StringBuffer();
    buf.writeln('🗺️ My ${days.length}-Day Sri Lanka Itinerary');
    buf.writeln('━' * 36);
    buf.writeln();
    final isOver = remaining < 0;
    buf.writeln('💰 Total: LKR ${_fmtNum(total)}');
    if (isOver) {
      buf.writeln('⚠️  Over budget by LKR ${_fmtNum(remaining.abs())}');
    } else {
      buf.writeln('✅ ${_fmtNum(remaining)} LKR remaining  •  $pct% used');
    }
    buf.writeln();

    for (int i = 0; i < days.length; i++) {
      final day = days[i] as Map<String, dynamic>;
      final base = day['base'] as String? ?? '';
      final dayCost = (day['day_cost_lkr'] as num?)?.toDouble();

      buf.write('📍 Day ${i + 1} — $base');
      if (dayCost != null) buf.write('  (LKR ${_fmtNum(dayCost)})');
      buf.writeln();

      final hotel = day['hotel'] as Map<String, dynamic>?;
      if (hotel != null) {
        final name = hotel['name'] ?? '';
        final rating = hotel['rating'];
        final price = (hotel['price_per_night_lkr'] as num?)?.toDouble();
        buf.write('   🏨 $name');
        if (rating != null) buf.write('  ⭐ $rating');
        if (price != null) buf.write('  •  LKR ${_fmtNum(price)}/night');
        buf.writeln();
      }

      final morning = day['morning'] as List? ?? [];
      if (morning.isNotEmpty) {
        final names = morning.map((a) => (a as Map)['name'] ?? '').join(', ');
        buf.writeln('   🌅 Morning: $names');
      }

      final afternoon = day['afternoon'] as List? ?? [];
      if (afternoon.isNotEmpty) {
        final names = afternoon.map((a) => (a as Map)['name'] ?? '').join(', ');
        buf.writeln('   ☀️  Afternoon: $names');
      }

      final evening = day['evening'] as String?;
      if (evening != null && evening.isNotEmpty) {
        buf.writeln('   🌙 Evening: $evening');
      }

      final foodTips = day['food_tips'] as String?;
      if (foodTips != null && foodTips.isNotEmpty) {
        buf.writeln('   🍽️  Food: $foodTips');
      }

      final schedule = day['schedule'] as List?;
      if (schedule != null && schedule.isNotEmpty) {
        buf.writeln('   🕐 Schedule:');
        for (final s in schedule) {
          final slot = s as Map<String, dynamic>;
          final time = slot['time'] as String? ?? '';
          final activity = slot['activity'] as String? ?? '';
          final duration = slot['duration'] as String? ?? '';
          buf.write('      $time  $activity');
          if (duration.isNotEmpty) buf.write(' ($duration)');
          buf.writeln();
        }
      }

      if (i < days.length - 1) {
        final nextBase = (days[i + 1] as Map<String, dynamic>)['base'] as String? ?? '';
        final leg = legLookup['$base|$nextBase'];
        if (leg != null) {
          final type = leg['transport_type'] ?? 'bus';
          final hours = (leg['duration_hours'] as num?)?.toDouble() ?? 0;
          final cost = (leg['cost_lkr'] as num?)?.toDouble() ?? 0;
          final mins = (hours * 60).round();
          final durLabel = mins < 60 ? '${mins}min' : '${hours.toStringAsFixed(1)}h';
          buf.writeln('   🚌 To $nextBase: $type  •  $durLabel  •  LKR ${_fmtNum(cost)}');
        }
      }
      buf.writeln();
    }

    if (returnLeg != null) {
      final from = returnLeg['from_place'] ?? '';
      final to = returnLeg['to_place'] ?? '';
      final type = returnLeg['transport_type'] ?? 'bus';
      final hours = (returnLeg['duration_hours'] as num?)?.toDouble() ?? 0;
      final cost = (returnLeg['cost_lkr'] as num?)?.toDouble() ?? 0;
      final mins = (hours * 60).round();
      final durLabel = mins < 60 ? '${mins}min' : '${hours.toStringAsFixed(1)}h';
      buf.writeln('🏠 Return: $from → $to  •  $type  •  $durLabel  •  LKR ${_fmtNum(cost)}');
      buf.writeln();
    }

    if (breakdown != null) {
      buf.writeln('━' * 36);
      buf.writeln('💳 Cost Breakdown');
      _bdLine(buf, '🏨 Hotels', breakdown['hotel_lkr']);
      _bdLine(buf, '🍽️  Food', breakdown['food_lkr']);
      _bdLine(buf, '🎭 Activities', breakdown['activities_lkr']);
      _bdLine(buf, '🚌 Transport', breakdown['transport_lkr']);
      if ((breakdown['return_transport_lkr'] as num?)?.toDouble() != null &&
          (breakdown['return_transport_lkr'] as num).toDouble() > 0) {
        _bdLine(buf, '🏠 Return Journey', breakdown['return_transport_lkr']);
      }
      buf.writeln();
    }

    buf.writeln('━' * 36);
    buf.writeln('Generated with TravelLanka 🇱🇰');
    buf.write('Plan your Sri Lanka trip at TravelLanka');

    return buf.toString();
  }

  static void _bdLine(StringBuffer buf, String label, dynamic value) {
    final amt = (value as num?)?.toDouble();
    if (amt != null && amt > 0) {
      buf.writeln('   $label: LKR ${_fmtNum(amt)}');
    }
  }

  static String _fmtNum(double v) => v
      .toStringAsFixed(0)
      .replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
}

class _ItineraryCardState extends State<ItineraryCard> {
  int _selectedDay = 0;
  bool _showBreakdown = false;

  // Weather: destination name → fetched data (null = fetch failed)
  final Map<String, Map<String, dynamic>?> _weatherCache = {};
  final Set<String> _loadingWeather = {};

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
    final returnLeg = widget.data['return_leg'] as Map<String, dynamic>?;
    final rentalOptions = widget.data['rental_options'] as List? ?? [];
    final totalCost = (widget.data['total_cost_lkr'] as num?)?.toDouble() ?? 0;
    final remaining =
        (widget.data['remaining_budget_lkr'] as num?)?.toDouble() ?? 0;
    final budget = totalCost + remaining;
    final breakdown = widget.data['cost_breakdown'] as Map<String, dynamic>?;
    final feedback = widget.data['feedback'] as String?;
    final isOver = remaining < 0;
    final legLookup = _buildLegLookup(legs);

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0F1525),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isOver
              ? Colors.red.withValues(alpha: 0.20)
              : const Color(0xFF2176FF).withValues(alpha: 0.14),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.40),
            blurRadius: 32,
            offset: const Offset(0, 12),
          ),
          BoxShadow(
            color: isOver
                ? Colors.red.withValues(alpha: 0.07)
                : const Color(0xFF2176FF).withValues(alpha: 0.07),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(totalCost, budget, remaining, isOver, days.length),
          _buildViewMapButton(context),
          if (days.isNotEmpty) ...[
            _buildDayTabs(days),
            _buildDayContent(days, legLookup),
          ],
          if (returnLeg != null) ...[
            _buildReturnLeg(returnLeg),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
              child: TransportComparisonCard(
                fromPlace: returnLeg['from_place'] as String? ?? '',
                toPlace: returnLeg['to_place'] as String? ?? '',
                currentMode: returnLeg['transport_type'] as String?,
              ),
            ),
            if ((returnLeg['transport_type'] as String? ?? '').toLowerCase().contains('bus'))
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
                child: _BusSchedulePanel(
                  fromCity: returnLeg['from_place'] as String? ?? '',
                  toCity: returnLeg['to_place'] as String? ?? '',
                ),
              ),
          ],
          if (breakdown != null) _buildCostBreakdown(breakdown),
          if (rentalOptions.isNotEmpty) _buildRentalOptions(rentalOptions),
          if (feedback != null && feedback.isNotEmpty) _buildFeedback(feedback),
        ],
      ),
    );
  }

  // ── Share ─────────────────────────────────────────────────────────────────

  void _shareItinerary() {
    Share.share(
      ItineraryCard.buildShareText(widget.data),
      subject: 'My Sri Lanka Itinerary — TravelLanka',
    );
  }

  // ── Header ────────────────────────────────────────────────────────────────

  Widget _buildHeader(
    double total,
    double budget,
    double remaining,
    bool isOver,
    int numDays,
  ) {
    final delta = widget.costDelta;
    final hasDelta = delta != null && delta.abs() > 0;
    final deltaIsUp = hasDelta && delta > 0;
    final pct = budget > 0 ? (total / budget).clamp(0.0, 1.0).toDouble() : 0.0;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isOver
              ? [const Color(0xFF2A0E0E), const Color(0xFF1A0808)]
              : [const Color(0xFF0F1E36), const Color(0xFF0A1628)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.map_outlined, color: Color(0xFF33A1FD), size: 16),
              const SizedBox(width: 8),
              Text(
                '$numDays-Day Sri Lanka Itinerary',
                style: const TextStyle(
                  color: Color(0xFFFDFFFC),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.1,
                ),
              ),
              const Spacer(),
              if (widget.isReplan) ...[
                _replanBadge(),
                const SizedBox(width: 6),
              ],
              _statusBadge(isOver),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _shareItinerary,
                child: const Icon(Icons.ios_share_outlined, color: Color(0xFF9AA5C4), size: 17),
              ),
            ],
          ),
          if (hasDelta) ...[
            const SizedBox(height: 8),
            _costDeltaRow(delta, deltaIsUp),
          ],
          const SizedBox(height: 14),
          // Budget display
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Total Cost',
                    style: TextStyle(color: Color(0xFF6B7A99), fontSize: 10, letterSpacing: 0.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'LKR ${_fmt(total)}',
                    style: const TextStyle(
                      color: Color(0xFFFDFFFC),
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    isOver ? 'Over Budget' : 'Remaining',
                    style: const TextStyle(color: Color(0xFF6B7A99), fontSize: 10, letterSpacing: 0.5),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isOver
                        ? '-LKR ${_fmt(remaining.abs())}'
                        : 'LKR ${_fmt(remaining)}',
                    style: TextStyle(
                      color: isOver ? Colors.redAccent : const Color(0xFF40C9A2),
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: isOver ? 1.0 : pct,
              backgroundColor: Colors.white.withValues(alpha: 0.07),
              valueColor: AlwaysStoppedAnimation<Color>(
                isOver ? Colors.redAccent : const Color(0xFF40C9A2),
              ),
              minHeight: 7,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            isOver
                ? 'Budget exceeded by ${((total / budget - 1) * 100).toStringAsFixed(0)}%'
                : '${(pct * 100).toStringAsFixed(0)}% of budget used',
            style: const TextStyle(color: Color(0xFF6B7A99), fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _replanBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFFB347).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFFB347).withValues(alpha: 0.6), width: 0.8),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.refresh, color: Color(0xFFFFB347), size: 10),
          SizedBox(width: 3),
          Text(
            'Re-planned',
            style: TextStyle(color: Color(0xFFFFB347), fontSize: 9, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _costDeltaRow(double delta, bool isUp) {
    final color = isUp ? const Color(0xFFFF7F7F) : const Color(0xFF40C9A2);
    final icon = isUp ? Icons.arrow_upward : Icons.arrow_downward;
    final label = isUp
        ? '+LKR ${_fmt(delta.abs())} more than before'
        : '-LKR ${_fmt(delta.abs())} cheaper than before';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 11),
          const SizedBox(width: 5),
          Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildViewMapButton(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ItineraryMapScreen(itinerary: widget.data),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 10, 14, 2),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFF2176FF).withValues(alpha: 0.10),
              const Color(0xFF33A1FD).withValues(alpha: 0.06),
            ],
          ),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.22)),
        ),
        child: const Row(
          children: [
            Icon(Icons.map_outlined, color: Color(0xFF33A1FD), size: 16),
            SizedBox(width: 8),
            Text(
              'View Trip on Map',
              style: TextStyle(
                color: Color(0xFF33A1FD),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            Spacer(),
            Icon(Icons.chevron_right, color: Color(0xFF33A1FD), size: 18),
          ],
        ),
      ),
    );
  }

  Widget _statusBadge(bool isOver) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isOver
            ? Colors.red.withValues(alpha: 0.12)
            : const Color(0xFF40C9A2).withValues(alpha: 0.12),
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
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
      child: Row(
        children: List.generate(days.length, (i) {
          final day = days[i] as Map<String, dynamic>;
          final selected = _selectedDay == i;
          return GestureDetector(
            onTap: () => setState(() => _selectedDay = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                gradient: selected
                    ? const LinearGradient(
                        colors: [Color(0xFF2176FF), Color(0xFF33A1FD)],
                      )
                    : null,
                color: selected ? null : const Color(0xFF2176FF).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected ? Colors.transparent : const Color(0xFF2176FF).withValues(alpha: 0.22),
                ),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: const Color(0xFF2176FF).withValues(alpha: 0.42),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                'Day ${day['day']}',
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xFF9AA5C4),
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

  Widget _buildDayContent(
    List days,
    Map<String, Map<String, dynamic>> legLookup,
  ) {
    final day = days[_selectedDay] as Map<String, dynamic>;
    final base = day['base'] as String? ?? '';
    final hotel = day['hotel'] as Map<String, dynamic>?;
    final morning = day['morning'] as List? ?? [];
    final afternoon = day['afternoon'] as List? ?? [];
    final evening = day['evening'] as String? ?? '';
    final dayCost = (day['day_cost_lkr'] as num?)?.toDouble() ?? 0;
    final guidance = day['guidance'] as String?;
    final foodTips = day['food_tips'] as String?;
    final schedule = day['schedule'] as List?;

    // Find the incoming travel leg for this day (from previous day's base)
    Map<String, dynamic>? incomingLeg;
    if (_selectedDay > 0) {
      final prevBase =
          (days[_selectedDay - 1] as Map<String, dynamic>)['base'] as String? ??
          '';
      incomingLeg = legLookup['$prevBase|$base'];
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (incomingLeg != null) ...[
            _buildTravelLeg(incomingLeg),
            const SizedBox(height: 4),
            TransportComparisonCard(
              fromPlace: incomingLeg['from_place'] as String? ?? '',
              toPlace: incomingLeg['to_place'] as String? ?? '',
              currentMode: incomingLeg['transport_type'] as String?,
            ),
            if ((incomingLeg['transport_type'] as String? ?? '').toLowerCase().contains('bus'))
              _BusSchedulePanel(
                fromCity: incomingLeg['from_place'] as String? ?? '',
                toCity: incomingLeg['to_place'] as String? ?? '',
              ),
            const SizedBox(height: 10),
          ],
          // Step-by-step guidance card
          if (guidance != null && guidance.isNotEmpty) ...[
            _buildInfoCard(
              icon: Icons.directions_outlined,
              iconColor: const Color(0xFF33A1FD),
              bgColor: const Color(0xFF33A1FD),
              label: 'How to Get There',
              body: guidance,
            ),
            const SizedBox(height: 10),
          ],
          // Location + day cost row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF33A1FD).withValues(alpha: 0.15),
                  ),
                  child: const Icon(Icons.location_on, color: Color(0xFF33A1FD), size: 14),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    base,
                    style: const TextStyle(
                      color: Color(0xFFFDFFFC),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF40C9A2).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF40C9A2).withValues(alpha: 0.25)),
                  ),
                  child: Text(
                    'LKR ${_fmt(dayCost)}',
                    style: const TextStyle(
                      color: Color(0xFF40C9A2),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _buildWeatherTile(day),
          if (hotel != null) _buildHotelCard(hotel),
          if (morning.isNotEmpty) ...[
            _timeLabel('🌅  Morning'),
            ...morning.map((a) => _attractionTile(a as Map<String, dynamic>)),
          ],
          if (afternoon.isNotEmpty) ...[
            _timeLabel('☀️  Afternoon'),
            ...afternoon.map((a) => _attractionTile(a as Map<String, dynamic>)),
          ],
          if (evening.isNotEmpty) ...[
            _timeLabel('🌙  Evening'),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 2),
              child: Text(
                evening,
                style: const TextStyle(
                  color: Color(0xFFCCCCCC),
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ),
          ],
          // Daily schedule timeline
          if (schedule != null && schedule.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildSchedule(schedule),
          ],
          // Food tips card
          if (foodTips != null && foodTips.isNotEmpty) ...[
            const SizedBox(height: 6),
            _buildInfoCard(
              icon: Icons.restaurant_outlined,
              iconColor: const Color(0xFFFFB347),
              bgColor: const Color(0xFFFFB347),
              label: 'Food & Dining',
              body: foodTips,
            ),
          ],
          const SizedBox(height: 10),
          _buildNearbyServicesPanel(day),
        ],
      ),
    );
  }

  // ── Weather tile ──────────────────────────────────────────────────────────

  Future<void> _fetchWeather(String dest, double lat, double lng) async {
    if (_weatherCache.containsKey(dest) || _loadingWeather.contains(dest)) return;
    if (!mounted) return;
    setState(() => _loadingWeather.add(dest));
    try {
      final data = await ApiService.getWeather(lat: lat, lng: lng);
      if (mounted) setState(() => _weatherCache[dest] = data);
    } catch (_) {
      if (mounted) setState(() => _weatherCache[dest] = null);
    } finally {
      if (mounted) setState(() => _loadingWeather.remove(dest));
    }
  }

  Widget _buildWeatherTile(Map<String, dynamic> day) {
    final dest = day['base'] as String? ?? '';
    final lat = (day['base_lat'] as num?)?.toDouble();
    final lng = (day['base_lng'] as num?)?.toDouble();

    if (lat == null || lng == null) return const SizedBox.shrink();

    // Auto-trigger fetch — safe because setState is called inside _fetchWeather
    if (!_weatherCache.containsKey(dest) && !_loadingWeather.contains(dest)) {
      _fetchWeather(dest, lat, lng);
    }

    final isLoading = _loadingWeather.contains(dest);
    if (isLoading) {
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF33A1FD).withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF33A1FD).withValues(alpha: 0.15)),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 14, height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF33A1FD)),
            ),
            SizedBox(width: 10),
            Text('Loading weather…', style: TextStyle(color: Color(0xFF6B7A99), fontSize: 12)),
          ],
        ),
      );
    }

    final weather = _weatherCache[dest];
    if (weather == null) return const SizedBox.shrink(); // fetch failed silently

    final temp = (weather['temperature'] as num?)?.toDouble();
    final feelsLike = (weather['feels_like'] as num?)?.toDouble();
    final humidity = weather['humidity'] as int?;
    final condition = weather['condition'] as String? ?? '';
    final description = weather['description'] as String? ?? '';
    final icon = weather['icon'] as String?;
    final windSpeed = (weather['wind_speed'] as num?)?.toDouble();
    final isOutdoor = weather['is_outdoor_friendly'] as bool? ?? true;

    final accent = isOutdoor ? const Color(0xFF40C9A2) : const Color(0xFF33A1FD);
    final outdoorLabel = isOutdoor ? 'Great for outdoors' : 'Consider indoor plans';
    final outdoorIcon = isOutdoor ? Icons.wb_sunny_outlined : Icons.umbrella_outlined;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: 0.08),
            const Color(0xFF0F1525),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Weather icon from OpenWeatherMap CDN
          if (icon != null)
            Image.network(
              'https://openweathermap.org/img/wn/$icon@2x.png',
              width: 46,
              height: 46,
              errorBuilder: (_, _, _) =>
                  Icon(Icons.wb_cloudy_outlined, color: accent, size: 32),
            )
          else
            Icon(Icons.wb_sunny_outlined, color: accent, size: 32),
          const SizedBox(width: 10),
          // Temp + condition
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (temp != null)
                      Text(
                        '${temp.toStringAsFixed(0)}°C',
                        style: const TextStyle(
                          color: Color(0xFFFDFFFC),
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                    if (temp != null && feelsLike != null)
                      Text(
                        '  feels ${feelsLike.toStringAsFixed(0)}°',
                        style: const TextStyle(color: Color(0xFF6B7A99), fontSize: 11),
                      ),
                  ],
                ),
                if (condition.isNotEmpty)
                  Text(
                    condition,
                    style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 12, height: 1.3),
                  ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    if (humidity != null) ...[
                      Icon(Icons.water_drop_outlined, color: const Color(0xFF33A1FD), size: 11),
                      const SizedBox(width: 2),
                      Text('$humidity%', style: const TextStyle(color: Color(0xFF6B7A99), fontSize: 10)),
                      const SizedBox(width: 8),
                    ],
                    if (windSpeed != null) ...[
                      Icon(Icons.air, color: const Color(0xFF6B7A99), size: 11),
                      const SizedBox(width: 2),
                      Text('${windSpeed.toStringAsFixed(1)} m/s',
                          style: const TextStyle(color: Color(0xFF6B7A99), fontSize: 10)),
                      const SizedBox(width: 8),
                    ],
                    if (description.isNotEmpty)
                      Flexible(
                        child: Text(
                          description,
                          style: const TextStyle(color: Color(0xFF555566), fontSize: 10),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          // Outdoor/indoor recommendation badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: accent.withValues(alpha: 0.30)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(outdoorIcon, color: accent, size: 14),
                const SizedBox(height: 3),
                SizedBox(
                  width: 60,
                  child: Text(
                    outdoorLabel,
                    style: TextStyle(color: accent, fontSize: 9, fontWeight: FontWeight.w600),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Nearby services panel — opens EmergencyScreen for the day's destination ──

  Widget _buildNearbyServicesPanel(Map<String, dynamic> day) {
    final base = day['base'] as String? ?? '';
    final lat = (day['base_lat'] as num?)?.toDouble();
    final lng = (day['base_lng'] as num?)?.toDouble();

    if (lat == null || lng == null) return const SizedBox.shrink();

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => EmergencyScreen(
            presetLat: lat,
            presetLng: lng,
            presetLocationName: base,
          ),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF9B59B6).withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: const Color(0xFF9B59B6).withValues(alpha: 0.22)),
        ),
        child: Row(
          children: [
            Container(
              width: 30, height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF9B59B6).withValues(alpha: 0.14),
              ),
              child: const Icon(Icons.local_hospital_outlined,
                  color: Color(0xFF9B59B6), size: 15),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Nearby Essential Services',
                    style: TextStyle(
                        color: Color(0xFF9B59B6),
                        fontSize: 12,
                        fontWeight: FontWeight.w700),
                  ),
                  Text(
                    'Hospitals · Pharmacies · Police near $base',
                    style: const TextStyle(color: Color(0xFF6B7A99), fontSize: 10),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios_rounded,
                color: Color(0xFF9B59B6), size: 12),
          ],
        ),
      ),
    );
  }

  // ── Generic info card (guidance / food tips) ──────────────────────────────

  Widget _buildInfoCard({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String label,
    required String body,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: bgColor.withValues(alpha: 0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: iconColor.withValues(alpha: 0.15),
            ),
            child: Icon(icon, color: iconColor, size: 13),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: iconColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: const TextStyle(
                    color: Color(0xFFCCCCCC),
                    fontSize: 12,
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

  // ── Daily schedule timeline ───────────────────────────────────────────────

  Widget _buildSchedule(List slots) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF40C9A2).withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF40C9A2).withValues(alpha: 0.20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.schedule_outlined, color: Color(0xFF40C9A2), size: 14),
              SizedBox(width: 6),
              Text('Daily Schedule',
                  style: TextStyle(color: Color(0xFF40C9A2), fontSize: 11, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 12),
          ...slots.map<Widget>((s) {
            final slot = s as Map<String, dynamic>;
            final time = slot['time'] as String? ?? '';
            final activity = slot['activity'] as String? ?? '';
            final duration = slot['duration'] as String? ?? '';
            final notes = slot['notes'] as String?;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 68,
                    child: Text(time,
                        style: const TextStyle(
                          color: Color(0xFF40C9A2),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        )),
                  ),
                  // Timeline dot + connector
                  Column(
                    children: [
                      Container(
                        width: 7, height: 7,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFF40C9A2),
                        ),
                      ),
                      Container(
                        width: 1, height: 30,
                        color: const Color(0xFF40C9A2).withValues(alpha: 0.20),
                        margin: const EdgeInsets.symmetric(vertical: 2),
                      ),
                    ],
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(activity,
                            style: const TextStyle(
                                color: Color(0xFFE6E6E6),
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                        Row(
                          children: [
                            Text(duration,
                                style: const TextStyle(color: Color(0xFF6B7A99), fontSize: 10)),
                            if (notes != null && notes.isNotEmpty) ...[
                              const Text('  ·  ',
                                  style: TextStyle(color: Color(0xFF444455), fontSize: 10)),
                              Expanded(
                                child: Text(notes,
                                    style: const TextStyle(
                                        color: Color(0xFF6B7A99), fontSize: 10),
                                    overflow: TextOverflow.ellipsis),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // ── Return journey leg ────────────────────────────────────────────────────

  Widget _buildReturnLeg(Map<String, dynamic> leg) {
    final from = leg['from_place'] as String? ?? '';
    final to = leg['to_place'] as String? ?? '';
    final type = (leg['transport_type'] as String? ?? 'bus').toLowerCase();
    final hours = (leg['duration_hours'] as num?)?.toDouble() ?? 0;
    final cost = (leg['cost_lkr'] as num?)?.toDouble() ?? 0;

    final icon = type.contains('train')
        ? Icons.train_outlined
        : type.contains('tuk')
            ? Icons.electric_rickshaw_outlined
            : type.contains('private')
                ? Icons.directions_car_outlined
                : Icons.directions_bus_outlined;

    final mins = (hours * 60).round();
    final durLabel = mins < 60 ? '${mins}min' : '${hours.toStringAsFixed(1)}h';

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 6, 14, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF40C9A2).withValues(alpha: 0.08),
            const Color(0xFF40C9A2).withValues(alpha: 0.04),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF40C9A2).withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF40C9A2).withValues(alpha: 0.15),
            ),
            child: const Icon(Icons.home_outlined, color: Color(0xFF40C9A2), size: 15),
          ),
          const SizedBox(width: 10),
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF40C9A2).withValues(alpha: 0.10),
            ),
            child: Icon(icon, color: const Color(0xFF40C9A2), size: 14),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Return Journey',
                  style: TextStyle(
                    color: Color(0xFF40C9A2),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '$from → $to  ·  $durLabel  ·  LKR ${_fmt(cost)}',
                  style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Hotel card with photo ─────────────────────────────────────────────────

  Widget _buildHotelCard(Map<String, dynamic> hotel) {
    final name = hotel['name'] as String? ?? 'Hotel';
    final price = (hotel['price_per_night_lkr'] as num?)?.toDouble();
    final rating = (hotel['rating'] as num?)?.toDouble();
    final photoUrl = hotel['photo_url'] as String?;
    final hasPhoto = photoUrl != null && photoUrl.isNotEmpty;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      height: hasPhoto ? 140 : 58,
      decoration: BoxDecoration(
        color: const Color(0xFF141C2E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFA3F7B5).withValues(alpha: 0.18)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasPhoto)
              Image.network(
                photoUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            // Gradient overlay for readability
            if (hasPhoto)
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.72),
                    ],
                    stops: const [0.3, 1.0],
                  ),
                ),
              ),
            // Content
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(
                      Icons.hotel,
                      color: hasPhoto ? Colors.white70 : const Color(0xFFA3F7B5),
                      size: 14,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        name,
                        style: TextStyle(
                          color: hasPhoto ? Colors.white : const Color(0xFFE6E6E6),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (rating != null) ...[
                      const Icon(Icons.star_rounded, color: Color(0xFFFFD700), size: 12),
                      const SizedBox(width: 2),
                      Text(
                        rating.toStringAsFixed(1),
                        style: TextStyle(
                          color: hasPhoto ? Colors.white70 : const Color(0xFFCCCCCC),
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (price != null)
                      Text(
                        'LKR ${_fmt(price)}/night',
                        style: const TextStyle(
                          color: Color(0xFF40C9A2),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Attraction tile with category badge ───────────────────────────────────

  static const _catIcons = <String, IconData>{
    'beach': Icons.beach_access_outlined,
    'nature': Icons.park_outlined,
    'temple': Icons.temple_hindu_outlined,
    'heritage': Icons.account_balance_outlined,
    'wildlife': Icons.pets_outlined,
    'viewpoint': Icons.landscape_outlined,
    'culture': Icons.museum_outlined,
    'adventure': Icons.hiking_outlined,
  };

  static const _catColors = <String, Color>{
    'beach': Color(0xFF33A1FD),
    'nature': Color(0xFF40C9A2),
    'temple': Color(0xFFFFB347),
    'heritage': Color(0xFFA3F7B5),
    'wildlife': Color(0xFFFF7F7F),
    'viewpoint': Color(0xFF9B59B6),
    'culture': Color(0xFFFFD700),
    'adventure': Color(0xFFFF6B35),
  };

  Widget _attractionTile(Map<String, dynamic> a) {
    final name = a['name'] as String? ?? '';
    final cat = (a['category'] as String? ?? 'attraction').toLowerCase();
    final icon = _catIcons[cat] ?? Icons.attractions_outlined;
    final color = _catColors[cat] ?? const Color(0xFF33A1FD);
    final photoUrl = a['photo_url'] as String?;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.14)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: (photoUrl != null && photoUrl.isNotEmpty)
                ? Image.network(
                    photoUrl,
                    width: 60,
                    height: 60,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _attractionIconBox(color, icon),
                  )
                : _attractionIconBox(color, icon),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: Color(0xFFFDFFFC),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    cat,
                    style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _attractionIconBox(Color color, IconData icon) {
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: color.withValues(alpha: 0.12),
      ),
      child: Icon(icon, color: color, size: 24),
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0A0F1E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF33A1FD).withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          Container(
            width: 28, height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF33A1FD).withValues(alpha: 0.12),
            ),
            child: Icon(icon, color: const Color(0xFF33A1FD), size: 14),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$from → $to',
              style: const TextStyle(
                color: Color(0xFFCCCCCC),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$durLabel  ·  LKR ${_fmt(cost)}',
            style: const TextStyle(color: Color(0xFF6B7A99), fontSize: 10),
          ),
        ],
      ),
    );
  }

  Widget _timeLabel(String label) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 4),
    child: Text(
      label,
      style: const TextStyle(
        color: Color(0xFF40C9A2),
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  // ── Cost breakdown ────────────────────────────────────────────────────────

  Widget _buildCostBreakdown(Map<String, dynamic> bd) {
    final hotelAmt       = (bd['hotel_lkr'] as num?)?.toDouble() ?? 0;
    final foodAmt        = (bd['food_lkr'] as num?)?.toDouble() ?? 0;
    final activitiesAmt  = (bd['activities_lkr'] as num?)?.toDouble() ?? 0;
    final transportAmt   = (bd['transport_lkr'] as num?)?.toDouble() ?? 0;
    final returnAmt      = (bd['return_transport_lkr'] as num?)?.toDouble() ?? 0;
    final fuelAmt        = (bd['fuel_cost_lkr'] as num?)?.toDouble() ?? 0;
    final totalBd = hotelAmt + foodAmt + activitiesAmt + transportAmt + returnAmt + fuelAmt;

    return GestureDetector(
      onTap: () => setState(() => _showBreakdown = !_showBreakdown),
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 6, 14, 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF2176FF).withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.16)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(Icons.bar_chart_rounded, color: Color(0xFF33A1FD), size: 15),
                const SizedBox(width: 7),
                const Text(
                  'Cost Breakdown',
                  style: TextStyle(color: Color(0xFFCCCCCC), fontSize: 13, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                Icon(
                  _showBreakdown ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                  color: const Color(0xFF33A1FD),
                  size: 18,
                ),
              ],
            ),
            if (_showBreakdown) ...[
              const SizedBox(height: 14),
              _bdRow('🏨  Hotels', hotelAmt, pct: totalBd > 0 ? hotelAmt / totalBd : 0),
              _bdRow('🍽️  Food', foodAmt, pct: totalBd > 0 ? foodAmt / totalBd : 0),
              _bdRow('🎭  Activities', activitiesAmt, pct: totalBd > 0 ? activitiesAmt / totalBd : 0),
              _bdRow('🚌  Transport', transportAmt, pct: totalBd > 0 ? transportAmt / totalBd : 0),
              if (returnAmt > 0)
                _bdRow('🏠  Return Journey', returnAmt, pct: totalBd > 0 ? returnAmt / totalBd : 0),
              if (fuelAmt > 0)
                _bdRow('⛽  Fuel (Private Vehicle)', fuelAmt, pct: totalBd > 0 ? fuelAmt / totalBd : 0),
            ],
          ],
        ),
      ),
    );
  }

  Widget _bdRow(String label, dynamic value, {double pct = 0}) {
    final amt = (value as num?)?.toDouble() ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 12)),
              Text(
                'LKR ${_fmt(amt)}',
                style: const TextStyle(
                  color: Color(0xFFFDFFFC),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pct.clamp(0.0, 1.0),
              backgroundColor: Colors.white.withValues(alpha: 0.06),
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF2176FF)),
              minHeight: 4,
            ),
          ),
        ],
      ),
    );
  }

  // ── Feedback ──────────────────────────────────────────────────────────────

  Widget _buildFeedback(String text) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF40C9A2).withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: const Color(0xFF40C9A2).withValues(alpha: 0.22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26, height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF40C9A2).withValues(alpha: 0.15),
            ),
            child: const Icon(Icons.lightbulb_outline, color: Color(0xFF40C9A2), size: 13),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Color(0xFFCCCCCC),
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Vehicle rental options ────────────────────────────────────────────────

  static const _vehicleIcons = <String, IconData>{
    'car': Icons.directions_car_outlined,
    'van': Icons.airport_shuttle_outlined,
    'scooter': Icons.two_wheeler_outlined,
    'tuk-tuk': Icons.electric_rickshaw_outlined,
    'tuk_tuk': Icons.electric_rickshaw_outlined,
  };

  Widget _buildRentalOptions(List options) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFF6B35).withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFF6B35).withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.directions_car_outlined, color: Color(0xFFFF6B35), size: 15),
              SizedBox(width: 7),
              Text(
                'Vehicle Rental Options',
                style: TextStyle(color: Color(0xFFFF6B35), fontSize: 12, fontWeight: FontWeight.w700),
              ),
              SizedBox(width: 6),
              Text('(optional self-drive)',
                  style: TextStyle(color: Color(0xFF6B7A99), fontSize: 10)),
            ],
          ),
          const SizedBox(height: 12),
          ...options.map<Widget>((opt) {
            final o = opt as Map<String, dynamic>;
            final type = (o['vehicle_type'] as String? ?? 'Car');
            final perDay = (o['price_per_day_lkr'] as num?)?.toDouble() ?? 0;
            final total = (o['total_lkr'] as num?)?.toDouble() ?? 0;
            final notes = o['notes'] as String? ?? '';
            final iconKey = type.toLowerCase().replaceAll(' ', '_');
            final icon = _vehicleIcons[iconKey] ?? Icons.directions_car_outlined;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF0A0F1E),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFF6B35).withValues(alpha: 0.18)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 34, height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFFF6B35).withValues(alpha: 0.12),
                    ),
                    child: Icon(icon, color: const Color(0xFFFF6B35), size: 16),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(type,
                            style: const TextStyle(
                                color: Color(0xFFE6E6E6), fontSize: 12, fontWeight: FontWeight.w600)),
                        if (notes.isNotEmpty)
                          Text(notes,
                              style: const TextStyle(
                                  color: Color(0xFF6B7A99), fontSize: 10, height: 1.3)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('LKR ${_fmt(total)}',
                          style: const TextStyle(
                              color: Color(0xFFFF6B35), fontSize: 12, fontWeight: FontWeight.w700)),
                      Text('LKR ${_fmt(perDay)}/day',
                          style: const TextStyle(color: Color(0xFF6B7A99), fontSize: 10)),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  String _fmt(double v) => v
      .toStringAsFixed(0)
      .replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (m) => '${m[1]},',
      );
}

// ── Bus Schedule Panel ────────────────────────────────────────────────────────

class _BusSchedulePanel extends StatefulWidget {
  final String fromCity;
  final String toCity;
  const _BusSchedulePanel({required this.fromCity, required this.toCity});

  @override
  State<_BusSchedulePanel> createState() => _BusSchedulePanelState();
}

class _BusSchedulePanelState extends State<_BusSchedulePanel> {
  bool _expanded = false;
  bool _loading = false;
  List<dynamic>? _schedules;
  bool _fetchFailed = false;

  Future<void> _fetch() async {
    if (_schedules != null || _loading) return;
    setState(() => _loading = true);
    try {
      final data = await ApiService.getBusSchedules(
        fromCity: widget.fromCity,
        toCity: widget.toCity,
      );
      if (mounted) setState(() => _schedules = data['schedules'] as List? ?? []);
    } catch (_) {
      if (mounted) setState(() => _fetchFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  static const _classOrder = ['Expressway', 'Luxury', 'Semi Luxury', 'Normal'];
  static const _classColors = <String, Color>{
    'Expressway': Color(0xFF40C9A2),
    'Luxury':     Color(0xFF2176FF),
    'Semi Luxury': Color(0xFF9B59B6),
    'Normal':     Color(0xFFFFB347),
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFB347).withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFB347).withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () {
              setState(() => _expanded = !_expanded);
              if (_expanded) _fetch();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  const Icon(Icons.directions_bus_outlined, color: Color(0xFFFFB347), size: 14),
                  const SizedBox(width: 8),
                  const Text(
                    'Bus Departures',
                    style: TextStyle(
                      color: Color(0xFFFFB347),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    _expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                    color: const Color(0xFFFFB347),
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            const Divider(color: Color(0x22FFB347), height: 1),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(14),
                child: Center(
                  child: SizedBox(
                    width: 16, height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFFFB347)),
                  ),
                ),
              )
            else if (_fetchFailed || (_schedules != null && _schedules!.isEmpty))
              const Padding(
                padding: EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Text(
                  'No direct bus schedules found for this route.',
                  style: TextStyle(color: Color(0xFF6B7A99), fontSize: 11),
                ),
              )
            else if (_schedules != null)
              ..._buildGroupedRows(),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildGroupedRows() {
    final grouped = <String, List<dynamic>>{};
    for (final s in _schedules!) {
      final cls = (s['service_class'] as String?) ?? 'Normal';
      grouped.putIfAbsent(cls, () => []).add(s);
    }

    final widgets = <Widget>[];
    for (final cls in _classOrder) {
      final rows = grouped[cls];
      if (rows == null) continue;
      final color = _classColors[cls] ?? const Color(0xFFFFB347);

      widgets.add(Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
        child: Text(
          '$cls  •  ${rows.length} bus${rows.length == 1 ? '' : 'es'}',
          style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.w700),
        ),
      ));

      for (final s in rows.take(5)) {
        final dep = s['departure_time'] as String? ?? '';
        final arr = s['arrival_time'] as String?;
        final operator = s['operator'] as String?;
        widgets.add(Padding(
          padding: const EdgeInsets.fromLTRB(12, 3, 12, 3),
          child: Row(
            children: [
              SizedBox(
                width: 46,
                child: Text(
                  dep,
                  style: const TextStyle(
                    color: Color(0xFFE6E6E6),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (arr != null) ...[
                const Icon(Icons.arrow_forward, color: Color(0xFF444455), size: 11),
                const SizedBox(width: 4),
                Text(arr, style: const TextStyle(color: Color(0xFF6B7A99), fontSize: 11)),
              ],
              const Spacer(),
              if (operator != null && operator.isNotEmpty)
                Text(
                  operator,
                  style: const TextStyle(color: Color(0xFF555566), fontSize: 10),
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ));
      }

      if (rows.length > 5) {
        widgets.add(Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: Text(
            '+${rows.length - 5} more departures',
            style: const TextStyle(color: Color(0xFF6B7A99), fontSize: 10),
          ),
        ));
      }
    }

    widgets.add(const SizedBox(height: 8));
    return widgets;
  }
}
