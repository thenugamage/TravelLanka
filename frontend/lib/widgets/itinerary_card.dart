import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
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

  // Nearby services: destination name → fetched data (null = not fetched yet)
  final Map<String, Map<String, dynamic>?> _servicesCache = {};
  final Set<String> _loadingServices = {};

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
              const Icon(
                Icons.map_outlined,
                color: Color(0xFF33A1FD),
                size: 18,
              ),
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
              if (widget.isReplan) ...[
                _replanBadge(),
                const SizedBox(width: 6),
              ],
              _statusBadge(isOver),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: _shareItinerary,
                child: const Icon(Icons.ios_share_outlined, color: Color(0xFF9AA5C4), size: 18),
              ),
            ],
          ),
          if (hasDelta) ...[
            const SizedBox(height: 8),
            _costDeltaRow(delta, deltaIsUp),
          ],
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

  Widget _replanBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFFB347).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFFFB347).withValues(alpha: 0.7), width: 0.8),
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
        border: Border.all(color: color.withValues(alpha: 0.3)),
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF2176FF).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: const Color(0xFF2176FF).withValues(alpha: 0.30)),
        ),
        child: const Row(
          children: [
            Icon(Icons.map_outlined, color: Color(0xFF33A1FD), size: 15),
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
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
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
            const SizedBox(height: 8),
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
          const SizedBox(height: 8),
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
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF33A1FD).withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF33A1FD).withValues(alpha: 0.20)),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF33A1FD)),
            ),
            SizedBox(width: 10),
            Text('Loading weather…', style: TextStyle(color: Color(0xFF888888), fontSize: 12)),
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
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Weather icon from OpenWeatherMap CDN
          if (icon != null)
            Image.network(
              'https://openweathermap.org/img/wn/$icon@2x.png',
              width: 40,
              height: 40,
              errorBuilder: (_, _, _) =>
                  Icon(Icons.wb_cloudy_outlined, color: accent, size: 28),
            )
          else
            Icon(Icons.wb_sunny_outlined, color: accent, size: 28),
          const SizedBox(width: 8),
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
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    if (temp != null && feelsLike != null)
                      Text(
                        '  feels ${feelsLike.toStringAsFixed(0)}°',
                        style: const TextStyle(color: Color(0xFF888888), fontSize: 11),
                      ),
                    if (temp != null) const SizedBox(width: 6),
                    if (condition.isNotEmpty)
                      Text(
                        condition,
                        style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 12),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    if (humidity != null) ...[
                      Icon(Icons.water_drop_outlined, color: const Color(0xFF33A1FD), size: 11),
                      const SizedBox(width: 2),
                      Text('$humidity%', style: const TextStyle(color: Color(0xFF888888), fontSize: 10)),
                      const SizedBox(width: 8),
                    ],
                    if (windSpeed != null) ...[
                      Icon(Icons.air, color: const Color(0xFF888888), size: 11),
                      const SizedBox(width: 2),
                      Text('${windSpeed.toStringAsFixed(1)} m/s',
                          style: const TextStyle(color: Color(0xFF888888), fontSize: 10)),
                      const SizedBox(width: 8),
                    ],
                    if (description.isNotEmpty)
                      Flexible(
                        child: Text(
                          description,
                          style: const TextStyle(color: Color(0xFF666666), fontSize: 10),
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
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: accent.withValues(alpha: 0.35)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(outdoorIcon, color: accent, size: 13),
                const SizedBox(height: 2),
                Text(
                  outdoorLabel,
                  style: TextStyle(color: accent, fontSize: 9, fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Nearby services panel ─────────────────────────────────────────────────

  Future<void> _fetchServices(
      String destination, double lat, double lng) async {
    if (_servicesCache.containsKey(destination) ||
        _loadingServices.contains(destination)) {
      return;
    }
    if (!mounted) { return; }
    setState(() => _loadingServices.add(destination));
    try {
      final full =
          await ApiService.getNearbyPlaces(lat: lat, lng: lng, radius: 3000);
      // Keep only the three service categories relevant to safety/health.
      final data = <String, dynamic>{
        'hospitals': full['hospitals'] ?? [],
        'police': full['police'] ?? [],
        'pharmacies': full['pharmacies'] ?? [],
      };
      if (mounted) setState(() => _servicesCache[destination] = data);
    } catch (_) {
      if (mounted) setState(() => _servicesCache[destination] = null);
    } finally {
      if (mounted) setState(() => _loadingServices.remove(destination));
    }
  }

  Widget _buildNearbyServicesPanel(Map<String, dynamic> day) {
    final base = day['base'] as String? ?? '';
    final lat = (day['base_lat'] as num?)?.toDouble();
    final lng = (day['base_lng'] as num?)?.toDouble();

    // No coordinates → can't query real places; hide the panel.
    if (lat == null || lng == null) return const SizedBox.shrink();

    final loaded = _servicesCache.containsKey(base);
    final loading = _loadingServices.contains(base);
    final data = _servicesCache[base];

    if (!loaded && !loading) {
      return GestureDetector(
        onTap: () => _fetchServices(base, lat, lng),
        child: Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: const Color(0xFF9B59B6).withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: const Color(0xFF9B59B6).withValues(alpha: 0.30)),
          ),
          child: const Row(
            children: [
              Icon(Icons.local_hospital_outlined,
                  color: Color(0xFF9B59B6), size: 14),
              SizedBox(width: 8),
              Text('Show Nearby Services',
                  style: TextStyle(
                      color: Color(0xFF9B59B6),
                      fontSize: 12,
                      fontWeight: FontWeight.w600)),
              Spacer(),
              Icon(Icons.chevron_right,
                  color: Color(0xFF9B59B6), size: 16),
            ],
          ),
        ),
      );
    }

    if (loading) {
      return Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFF9B59B6).withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: const Color(0xFF9B59B6).withValues(alpha: 0.30)),
        ),
        child: const Row(
          children: [
            SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Color(0xFF9B59B6))),
            SizedBox(width: 10),
            Text('Loading nearby services…',
                style: TextStyle(
                    color: Color(0xFF9B59B6), fontSize: 12)),
          ],
        ),
      );
    }

    if (data == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF9B59B6).withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
            color: const Color(0xFF9B59B6).withValues(alpha: 0.30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.local_hospital_outlined,
                  color: Color(0xFF9B59B6), size: 14),
              SizedBox(width: 6),
              Text('Nearby Essential Services',
                  style: TextStyle(
                      color: Color(0xFF9B59B6),
                      fontSize: 11,
                      fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 8),
          _serviceSection('Hospitals', Icons.local_hospital_outlined,
              data['hospitals']),
          _serviceSection(
              'Police', Icons.local_police_outlined, data['police']),
          _serviceSection('Pharmacies', Icons.medication_outlined,
              data['pharmacies']),
        ],
      ),
    );
  }

  Widget _serviceSection(
      String title, IconData icon, dynamic items) {
    final list =
        (items as List?)?.cast<Map<String, dynamic>>() ?? [];
    if (list.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF9B59B6), size: 12),
              const SizedBox(width: 5),
              Text(title,
                  style: const TextStyle(
                      color: Color(0xFFCCCCCC),
                      fontSize: 11,
                      fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 3),
          ...list.map((place) {
            final name = place['name'] as String? ?? '—';
            final openNow = place['open_now'] as bool?;
            return Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text('• $name',
                        style: const TextStyle(
                            color: Color(0xFF999999),
                            fontSize: 11,
                            height: 1.4)),
                  ),
                  if (openNow != null)
                    Text(
                      openNow ? 'Open' : 'Closed',
                      style: TextStyle(
                        color: openNow
                            ? const Color(0xFF40C9A2)
                            : Colors.redAccent,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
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

  // ── Generic info card (guidance / food tips) ──────────────────────────────

  Widget _buildInfoCard({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String label,
    required String body,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bgColor.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: bgColor.withValues(alpha: 0.30)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 14),
          const SizedBox(width: 8),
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
                const SizedBox(height: 3),
                Text(
                  body,
                  style: const TextStyle(
                    color: Color(0xFFCCCCCC),
                    fontSize: 12,
                    height: 1.4,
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
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF40C9A2).withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF40C9A2).withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.schedule_outlined, color: Color(0xFF40C9A2), size: 14),
              SizedBox(width: 6),
              Text('Daily Schedule', style: TextStyle(color: Color(0xFF40C9A2), fontSize: 11, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 8),
          ...slots.map<Widget>((s) {
            final slot = s as Map<String, dynamic>;
            final time = slot['time'] as String? ?? '';
            final activity = slot['activity'] as String? ?? '';
            final duration = slot['duration'] as String? ?? '';
            final notes = slot['notes'] as String?;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 72,
                    child: Text(time, style: const TextStyle(color: Color(0xFF40C9A2), fontSize: 10, fontWeight: FontWeight.w700)),
                  ),
                  Container(width: 1, height: 36, color: const Color(0xFF40C9A2).withValues(alpha: 0.3), margin: const EdgeInsets.only(right: 10)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(activity, style: const TextStyle(color: Color(0xFFE6E6E6), fontSize: 12, fontWeight: FontWeight.w600)),
                        Row(
                          children: [
                            Text(duration, style: const TextStyle(color: Color(0xFF888888), fontSize: 10)),
                            if (notes != null && notes.isNotEmpty) ...[
                              const Text('  •  ', style: TextStyle(color: Color(0xFF555555), fontSize: 10)),
                              Expanded(child: Text(notes, style: const TextStyle(color: Color(0xFF888888), fontSize: 10), overflow: TextOverflow.ellipsis)),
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
      margin: const EdgeInsets.fromLTRB(14, 4, 14, 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF40C9A2).withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF40C9A2).withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(Icons.home_outlined, color: Color(0xFF40C9A2), size: 14),
          const SizedBox(width: 8),
          Icon(icon, color: const Color(0xFF40C9A2), size: 14),
          const SizedBox(width: 8),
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
                  '$from → $to  •  $durLabel  •  LKR ${_fmt(cost)}',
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

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0E1320),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFA3F7B5).withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (photoUrl != null && photoUrl.isNotEmpty)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              child: Image.network(
                photoUrl,
                height: 110,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                const Icon(Icons.hotel, color: Color(0xFFA3F7B5), size: 15),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(
                      color: Color(0xFFE6E6E6),
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (rating != null) ...[
                  const Icon(
                    Icons.star_rounded,
                    color: Color(0xFFFFD700),
                    size: 12,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    rating.toStringAsFixed(1),
                    style: const TextStyle(
                      color: Color(0xFFCCCCCC),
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
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ],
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

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          if (photoUrl != null && photoUrl.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                photoUrl,
                width: 48,
                height: 48,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _attractionIconBox(color, icon),
              ),
            )
          else
            _attractionIconBox(color, icon),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              name,
              style: const TextStyle(color: Color(0xFFE6E6E6), fontSize: 12),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(cat, style: TextStyle(color: color, fontSize: 9)),
          ),
        ],
      ),
    );
  }

  Widget _attractionIconBox(Color color, IconData icon) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: color.withValues(alpha: 0.12),
      ),
      child: Icon(icon, color: color, size: 20),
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
          color: const Color(0xFF33A1FD).withValues(alpha: 0.3),
        ),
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
                fontWeight: FontWeight.w600,
              ),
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
            color: const Color(0xFF2176FF).withValues(alpha: 0.2),
          ),
        ),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(Icons.bar_chart, color: Color(0xFF33A1FD), size: 14),
                const SizedBox(width: 6),
                const Text(
                  'Cost Breakdown',
                  style: TextStyle(
                    color: Color(0xFFCCCCCC),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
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
              if (((bd['return_transport_lkr'] as num?)?.toDouble() ?? 0) > 0)
                _bdRow('🏠  Return Journey', bd['return_transport_lkr']),
              if (((bd['fuel_cost_lkr'] as num?)?.toDouble() ?? 0) > 0)
                _bdRow('⛽  Fuel (Private Vehicle)', bd['fuel_cost_lkr']),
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
          Text(
            label,
            style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 12),
          ),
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
        border: Border.all(
          color: const Color(0xFF40C9A2).withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.lightbulb_outline,
            color: Color(0xFF40C9A2),
            size: 13,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: Color(0xFFCCCCCC),
                fontSize: 12,
                height: 1.4,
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFF6B35).withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFF6B35).withValues(alpha: 0.30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.directions_car_outlined, color: Color(0xFFFF6B35), size: 14),
              SizedBox(width: 6),
              Text(
                'Vehicle Rental Options',
                style: TextStyle(color: Color(0xFFFF6B35), fontSize: 11, fontWeight: FontWeight.w700),
              ),
              SizedBox(width: 6),
              Text('(optional self-drive)', style: TextStyle(color: Color(0xFF888888), fontSize: 10)),
            ],
          ),
          const SizedBox(height: 10),
          ...options.map<Widget>((opt) {
            final o = opt as Map<String, dynamic>;
            final type = (o['vehicle_type'] as String? ?? 'Car');
            final perDay = (o['price_per_day_lkr'] as num?)?.toDouble() ?? 0;
            final total = (o['total_lkr'] as num?)?.toDouble() ?? 0;
            final notes = o['notes'] as String? ?? '';
            final iconKey = type.toLowerCase().replaceAll(' ', '_');
            final icon = _vehicleIcons[iconKey] ?? Icons.directions_car_outlined;
            return Container(
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF0E1320),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFF6B35).withValues(alpha: 0.20)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0xFFFF6B35).withValues(alpha: 0.12),
                    ),
                    child: Icon(icon, color: const Color(0xFFFF6B35), size: 15),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(type, style: const TextStyle(color: Color(0xFFE6E6E6), fontSize: 12, fontWeight: FontWeight.w600)),
                        if (notes.isNotEmpty)
                          Text(notes, style: const TextStyle(color: Color(0xFF888888), fontSize: 10, height: 1.3)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('LKR ${_fmt(total)}', style: const TextStyle(color: Color(0xFFFF6B35), fontSize: 12, fontWeight: FontWeight.w700)),
                      Text('LKR ${_fmt(perDay)}/day', style: const TextStyle(color: Color(0xFF888888), fontSize: 10)),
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
