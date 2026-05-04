import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../services/preferences_service.dart';
import '../widgets/itinerary_card.dart';

class PlanTripScreen extends StatefulWidget {
  const PlanTripScreen({super.key});

  @override
  State<PlanTripScreen> createState() => _PlanTripScreenState();
}

class _PlanTripScreenState extends State<PlanTripScreen> {
  // Form state
  int _days = 3;
  final _budgetController = TextEditingController(text: '50000');
  int _groupSize = 1;
  String _startLocation = 'Colombo';
  String _pace = 'moderate';
  String _accommodation = 'mid-range';
  final Set<String> _interests = {'Cultural'};
  final Set<String> _foodPrefs = {};
  String? _endLocation;                   // null = same as start
  final Set<String> _transportPrefs = {};
  bool _alreadyAtStart = false;
  bool _returnToStart = true;

  bool _isLoading = false;
  bool _isSaving = false;
  bool _isDetectingLocation = false;
  Map<String, dynamic>? _result;
  String? _error;

  static const _locations = [
    'Colombo', 'Kandy', 'Galle', 'Negombo', 'Jaffna', 'Anuradhapura',
    'Polonnaruwa', 'Sigiriya', 'Trincomalee', 'Batticaloa', 'Nuwara Eliya',
    'Ella', 'Mirissa', 'Unawatuna', 'Dambulla', 'Matara',
  ];

  static const _interestOptions = [
    ('Beach', Icons.beach_access),
    ('Cultural', Icons.museum),
    ('Wildlife', Icons.forest),
    ('Adventure', Icons.terrain),
    ('Food', Icons.restaurant),
    ('History', Icons.account_balance),
    ('Nature', Icons.nature),
    ('Waterfalls', Icons.water),
    ('Spiritual', Icons.temple_buddhist),
    ('City', Icons.location_city),
  ];

  static const _foodPrefOptions = [
    ('Rice & Curry', Icons.rice_bowl_outlined),
    ('Seafood', Icons.set_meal_outlined),
    ('Street Food', Icons.storefront_outlined),
    ('Hoppers', Icons.breakfast_dining_outlined),
    ('Kottu', Icons.flatware_outlined),
    ('Vegetarian', Icons.eco_outlined),
    ('Fine Dining', Icons.wine_bar_outlined),
    ('Tea & Snacks', Icons.emoji_food_beverage_outlined),
  ];

  static const _transportOptions = [
    ('Bus', Icons.directions_bus_outlined),
    ('Train', Icons.train_outlined),
    ('Tuk-tuk', Icons.electric_rickshaw_outlined),
    ('Private Car', Icons.directions_car_outlined),
    ('Ridehail', Icons.local_taxi_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _applyPrefs(PreferencesService.instance.prefs);
  }

  void _applyPrefs(TravelPrefs p) {
    _days = p.days;
    _budgetController.text = p.budgetLkr.toStringAsFixed(0);
    _groupSize = p.groupSize;
    _startLocation = p.startLocation;
    _pace = p.pace;
    _accommodation = p.accommodation;
    _interests
      ..clear()
      ..addAll(p.interests);
    _foodPrefs
      ..clear()
      ..addAll(p.foodPrefs);
    _transportPrefs
      ..clear()
      ..addAll(p.transportPrefs);
    _returnToStart = p.returnToStart;
  }

  Future<void> _savePrefs() async {
    final budget = double.tryParse(_budgetController.text.replaceAll(',', '')) ?? 50000;
    await PreferencesService.instance.save(TravelPrefs(
      startLocation: _startLocation,
      days: _days,
      budgetLkr: budget,
      groupSize: _groupSize,
      pace: _pace,
      accommodation: _accommodation,
      interests: _interests.toList(),
      foodPrefs: _foodPrefs.toList(),
      transportPrefs: _transportPrefs.toList(),
      returnToStart: _returnToStart,
    ));
  }

  @override
  void dispose() {
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final budget = double.tryParse(_budgetController.text.replaceAll(',', ''));
    if (budget == null || budget <= 0) {
      _setError('Enter a valid budget in LKR.');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
      _result = null;
    });

    try {
      final data = await ApiService.generateItinerary({
        'days': _days,
        'budget_lkr': budget,
        'group_size': _groupSize,
        'start_location': _startLocation,
        'end_location': _endLocation,
        'travel_pace': _pace,
        'accommodation_type': _accommodation,
        'interests': _interests.toList(),
        'food_preferences': _foodPrefs.toList(),
        'transport_preferences': _transportPrefs.toList(),
        'already_at_start': _alreadyAtStart,
        'return_to_start': _returnToStart,
      });
      if (mounted) {
        setState(() {
          _result = _normalise(data);
          _isLoading = false;
        });
        _scrollToResult();
        unawaited(_savePrefs());
      }
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _isLoading = false; });
    } catch (_) {
      if (mounted) setState(() { _error = 'Connection error. Is the server running?'; _isLoading = false; });
    }
  }

  Future<void> _save() async {
    final budget = double.tryParse(_budgetController.text.replaceAll(',', ''))!;
    setState(() => _isSaving = true);
    try {
      await ApiService.generateAndSave({
        'days': _days,
        'budget_lkr': budget,
        'group_size': _groupSize,
        'start_location': _startLocation,
        'end_location': _endLocation,
        'travel_pace': _pace,
        'accommodation_type': _accommodation,
        'interests': _interests.toList(),
        'food_preferences': _foodPrefs.toList(),
        'transport_preferences': _transportPrefs.toList(),
        'already_at_start': _alreadyAtStart,
        'return_to_start': _returnToStart,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Itinerary saved!'),
          backgroundColor: Color(0xFF40C9A2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on ApiException catch (e) {
      if (mounted) _setError(e.message);
    } catch (_) {
      if (mounted) _setError('Could not save itinerary.');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  // Backend returns days as List<ItineraryDay> but ItineraryCard expects
  // the same shape coming from the chat endpoint — normalise the keys.
  Map<String, dynamic> _normalise(Map<String, dynamic> raw) {
    final days = (raw['days'] as List?)?.map((d) {
      final day = Map<String, dynamic>.from(d as Map);
      // hotel comes as full object — itinerary_card already handles this
      // morning/afternoon come as List<AttractionItem> with 'name' key ✓
      return day;
    }).toList();

    final breakdown = raw['cost_breakdown'] as Map<String, dynamic>?;

    return {
      'days': days ?? [],
      'legs': raw['legs'] ?? [],
      'total_cost_lkr': raw['total_cost_lkr'],
      'remaining_budget_lkr': raw['remaining_budget_lkr'],
      'cost_breakdown': breakdown == null ? null : {
        'hotel_lkr': breakdown['hotel_lkr'],
        'food_lkr': breakdown['food_lkr'],
        'activities_lkr': breakdown['activities_lkr'],
        'transport_lkr': breakdown['transport_lkr'],
      },
      'feedback': raw['feedback'],
    };
  }

  void _setError(String msg) =>
      setState(() { _error = msg; _isLoading = false; });

  Future<void> _detectCurrentLocation() async {
    setState(() => _isDetectingLocation = true);
    final loc = await LocationService.instance.getCurrentLocation();
    if (!mounted) return;
    if (loc.hasLocation && loc.nearestPlace != null) {
      // snap to the nearest known city that exists in our dropdown list
      final nearest = loc.nearestPlace!;
      final match = _locations.firstWhere(
        (l) => l.toLowerCase() == nearest.toLowerCase(),
        orElse: () => _locations.first,
      );
      setState(() { _startLocation = match; _isDetectingLocation = false; });
    } else {
      setState(() => _isDetectingLocation = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(loc.error ?? 'Could not determine location.'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  final _scrollController = ScrollController();
  final _resultKey = GlobalKey();

  void _scrollToResult() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_resultKey.currentContext != null) {
        Scrollable.ensureVisible(
          _resultKey.currentContext!,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOut,
          alignment: 0.0,
        );
      }
    });
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1320),
      appBar: _buildAppBar(),
      body: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _section('Trip Duration'),
            _buildDaysSlider(),
            _section('Budget (LKR)'),
            _buildBudgetField(),
            _section('Group Size'),
            _buildGroupSizeRow(),
            _section('Starting Location'),
            _buildLocationDropdown(),
            _section('End Location'),
            _buildEndLocationDropdown(),
            _section('Travel Pace'),
            _buildPaceChips(),
            _section('Transport'),
            _buildTransportChips(),
            _section('Accommodation'),
            _buildAccomChips(),
            _section('Interests'),
            _buildInterestGrid(),
            _section('Food Preferences'),
            _buildFoodPrefChips(),
            _section('Trip Options'),
            _buildTripOptions(),
            const SizedBox(height: 28),
            _buildGenerateButton(),
            if (_error != null) ...[
              const SizedBox(height: 14),
              _buildErrorBanner(),
            ],
            if (_result != null) ...[
              const SizedBox(height: 20),
              _buildResultSection(),
            ],
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: const Color(0xFF141115),
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new,
            color: Color(0xFF33A1FD), size: 18),
        onPressed: () => Navigator.pop(context),
      ),
      title: const Text(
        'Plan Your Trip',
        style: TextStyle(
          color: Color(0xFFFDFFFC),
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(
          height: 1,
          color: const Color(0xFF2176FF).withValues(alpha: 0.2),
        ),
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 8),
        child: Text(
          title,
          style: const TextStyle(
            color: Color(0xFFCCCCCC),
            fontSize: 12,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
      );

  // ── Days slider ───────────────────────────────────────────────────────────

  Widget _buildDaysSlider() {
    return _card(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Duration',
                  style: TextStyle(color: Color(0xFFCCCCCC), fontSize: 13)),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2176FF), Color(0xFF33A1FD)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$_days ${_days == 1 ? "day" : "days"}',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: const Color(0xFF2176FF),
              inactiveTrackColor: const Color(0xFF2176FF).withValues(alpha: 0.2),
              thumbColor: const Color(0xFF33A1FD),
              overlayColor: const Color(0xFF2176FF).withValues(alpha: 0.15),
              trackHeight: 4,
            ),
            child: Slider(
              value: _days.toDouble(),
              min: 1,
              max: 14,
              divisions: 13,
              onChanged: (v) => setState(() => _days = v.round()),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              Text('1 day',
                  style: TextStyle(color: Color(0xFF888888), fontSize: 10)),
              Text('14 days',
                  style: TextStyle(color: Color(0xFF888888), fontSize: 10)),
            ],
          ),
        ],
      ),
    );
  }

  // ── Budget field ──────────────────────────────────────────────────────────

  Widget _buildBudgetField() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
        child: TextField(
          controller: _budgetController,
          keyboardType: TextInputType.number,
          style: const TextStyle(
              color: Color(0xFFFDFFFC),
              fontSize: 20,
              fontWeight: FontWeight.w700),
          decoration: InputDecoration(
            filled: true,
            fillColor: const Color(0xFF1A2035),
            prefixText: 'LKR  ',
            prefixStyle: const TextStyle(
                color: Color(0xFF33A1FD),
                fontSize: 14,
                fontWeight: FontWeight.w600),
            hintText: '50,000',
            hintStyle:
                const TextStyle(color: Color(0xFF555555), fontSize: 20),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                  color: const Color(0xFF2176FF).withValues(alpha: 0.3)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(
                  color: Color(0xFF33A1FD), width: 1.2),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          ),
        ),
      ),
    );
  }

  // ── Group size ────────────────────────────────────────────────────────────

  Widget _buildGroupSizeRow() {
    return _card(
      child: Row(
        children: [
          const Icon(Icons.people_outline, color: Color(0xFF33A1FD), size: 18),
          const SizedBox(width: 10),
          const Text('Travellers',
              style: TextStyle(color: Color(0xFFCCCCCC), fontSize: 13)),
          const Spacer(),
          _counter(
            value: _groupSize,
            onDecrement: _groupSize > 1
                ? () => setState(() => _groupSize--)
                : null,
            onIncrement: _groupSize < 20
                ? () => setState(() => _groupSize++)
                : null,
          ),
        ],
      ),
    );
  }

  Widget _counter({
    required int value,
    VoidCallback? onDecrement,
    VoidCallback? onIncrement,
  }) {
    return Row(
      children: [
        _roundBtn(Icons.remove, onDecrement),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            '$value',
            style: const TextStyle(
                color: Color(0xFFFDFFFC),
                fontSize: 18,
                fontWeight: FontWeight.w700),
          ),
        ),
        _roundBtn(Icons.add, onIncrement),
      ],
    );
  }

  Widget _roundBtn(IconData icon, VoidCallback? onTap) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: enabled
              ? const Color(0xFF2176FF).withValues(alpha: 0.15)
              : const Color(0xFF333333).withValues(alpha: 0.4),
          border: Border.all(
            color: enabled
                ? const Color(0xFF2176FF).withValues(alpha: 0.5)
                : const Color(0xFF444444),
          ),
        ),
        child: Icon(icon,
            color: enabled ? const Color(0xFF33A1FD) : const Color(0xFF555555),
            size: 16),
      ),
    );
  }

  // ── Location dropdown ─────────────────────────────────────────────────────

  Widget _buildLocationDropdown() {
    return _card(
      child: Row(
        children: [
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _startLocation,
                isExpanded: true,
                dropdownColor: const Color(0xFF1A2035),
                icon: const Icon(Icons.keyboard_arrow_down,
                    color: Color(0xFF33A1FD)),
                style: const TextStyle(
                    color: Color(0xFFFDFFFC),
                    fontSize: 14,
                    fontWeight: FontWeight.w600),
                items: _locations
                    .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                    .toList(),
                onChanged: (v) => setState(() => _startLocation = v!),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _isDetectingLocation ? null : _detectCurrentLocation,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _isDetectingLocation
                    ? const Color(0xFF40C9A2).withValues(alpha: 0.1)
                    : const Color(0xFF40C9A2).withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: const Color(0xFF40C9A2).withValues(alpha: 0.5)),
              ),
              child: _isDetectingLocation
                  ? const Padding(
                      padding: EdgeInsets.all(9),
                      child: CircularProgressIndicator(
                          color: Color(0xFF40C9A2), strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location,
                      color: Color(0xFF40C9A2), size: 17),
            ),
          ),
        ],
      ),
    );
  }

  // ── Pace chips ────────────────────────────────────────────────────────────

  Widget _buildPaceChips() {
    const options = [
      ('relaxed', Icons.spa_outlined),
      ('moderate', Icons.directions_walk),
      ('fast', Icons.directions_run),
    ];
    return Row(
      children: options.map((o) {
        final selected = _pace == o.$1;
        return Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _pace = o.$1),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                gradient: selected
                    ? const LinearGradient(
                        colors: [Color(0xFF2176FF), Color(0xFF33A1FD)])
                    : null,
                color: selected
                    ? null
                    : const Color(0xFF1A2035),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected
                      ? Colors.transparent
                      : const Color(0xFF2176FF).withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                children: [
                  Icon(o.$2,
                      color: selected
                          ? Colors.white
                          : const Color(0xFF888888),
                      size: 18),
                  const SizedBox(height: 4),
                  Text(
                    o.$1[0].toUpperCase() + o.$1.substring(1),
                    style: TextStyle(
                      color: selected
                          ? Colors.white
                          : const Color(0xFF888888),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── Accommodation chips ───────────────────────────────────────────────────

  Widget _buildAccomChips() {
    const options = [
      ('budget', Icons.home_outlined),
      ('mid-range', Icons.hotel_outlined),
      ('luxury', Icons.star_outline),
    ];
    return Row(
      children: options.map((o) {
        final selected = _accommodation == o.$1;
        final label = o.$1 == 'mid-range'
            ? 'Mid-Range'
            : o.$1[0].toUpperCase() + o.$1.substring(1);
        return Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _accommodation = o.$1),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: selected
                    ? const Color(0xFF40C9A2).withValues(alpha: 0.15)
                    : const Color(0xFF1A2035),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: selected
                      ? const Color(0xFF40C9A2)
                      : const Color(0xFF2176FF).withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                children: [
                  Icon(o.$2,
                      color: selected
                          ? const Color(0xFF40C9A2)
                          : const Color(0xFF888888),
                      size: 18),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    style: TextStyle(
                      color: selected
                          ? const Color(0xFF40C9A2)
                          : const Color(0xFF888888),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── Interest grid ─────────────────────────────────────────────────────────

  Widget _buildInterestGrid() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _interestOptions.map((opt) {
        final selected = _interests.contains(opt.$1);
        return GestureDetector(
          onTap: () => setState(() {
            if (selected) {
              _interests.remove(opt.$1);
            } else {
              _interests.add(opt.$1);
            }
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              gradient: selected
                  ? const LinearGradient(
                      colors: [Color(0xFF2176FF), Color(0xFF33A1FD)])
                  : null,
              color: selected ? null : const Color(0xFF1A2035),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected
                    ? Colors.transparent
                    : const Color(0xFF2176FF).withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(opt.$2,
                    size: 14,
                    color: selected
                        ? Colors.white
                        : const Color(0xFF888888)),
                const SizedBox(width: 6),
                Text(
                  opt.$1,
                  style: TextStyle(
                    color: selected
                        ? Colors.white
                        : const Color(0xFF888888),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── End location dropdown ─────────────────────────────────────────────────

  Widget _buildEndLocationDropdown() {
    return _card(
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: _endLocation,
          isExpanded: true,
          dropdownColor: const Color(0xFF1A2035),
          icon: const Icon(Icons.keyboard_arrow_down, color: Color(0xFF33A1FD)),
          style: const TextStyle(
              color: Color(0xFFFDFFFC),
              fontSize: 14,
              fontWeight: FontWeight.w600),
          items: [
            const DropdownMenuItem<String?>(
              value: null,
              child: Text('Same as start',
                  style: TextStyle(color: Color(0xFF888888))),
            ),
            ..._locations.map(
              (l) => DropdownMenuItem<String?>(value: l, child: Text(l)),
            ),
          ],
          onChanged: (v) => setState(() => _endLocation = v),
        ),
      ),
    );
  }

  // ── Transport chips ───────────────────────────────────────────────────────

  Widget _buildTransportChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _transportOptions.map((opt) {
        final selected = _transportPrefs.contains(opt.$1);
        return GestureDetector(
          onTap: () => setState(() {
            if (selected) {
              _transportPrefs.remove(opt.$1);
            } else {
              _transportPrefs.add(opt.$1);
            }
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xFF40C9A2).withValues(alpha: 0.15)
                  : const Color(0xFF1A2035),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected
                    ? const Color(0xFF40C9A2)
                    : const Color(0xFF2176FF).withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(opt.$2,
                    size: 14,
                    color: selected
                        ? const Color(0xFF40C9A2)
                        : const Color(0xFF888888)),
                const SizedBox(width: 6),
                Text(
                  opt.$1,
                  style: TextStyle(
                    color: selected
                        ? const Color(0xFF40C9A2)
                        : const Color(0xFF888888),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── Trip options toggles ──────────────────────────────────────────────────

  Widget _buildTripOptions() {
    return _card(
      child: Column(
        children: [
          _buildToggleRow(
            icon: Icons.location_on_outlined,
            label: "I'm already at the starting location",
            sublabel: 'Skips Day 1 hotel cost',
            value: _alreadyAtStart,
            onChanged: (v) => setState(() => _alreadyAtStart = v),
          ),
          const Divider(color: Color(0xFF2A3350), height: 20),
          _buildToggleRow(
            icon: Icons.replay_outlined,
            label: 'Return to starting location',
            sublabel: 'Includes return journey in cost',
            value: _returnToStart,
            onChanged: (v) => setState(() => _returnToStart = v),
          ),
        ],
      ),
    );
  }

  Widget _buildToggleRow({
    required IconData icon,
    required String label,
    required String sublabel,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF33A1FD), size: 18),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(
                      color: Color(0xFFCCCCCC),
                      fontSize: 13,
                      fontWeight: FontWeight.w500)),
              const SizedBox(height: 2),
              Text(sublabel,
                  style: const TextStyle(
                      color: Color(0xFF666666), fontSize: 11)),
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeThumbColor: const Color(0xFF33A1FD),
          activeTrackColor: const Color(0xFF2176FF).withValues(alpha: 0.35),
          inactiveThumbColor: const Color(0xFF555555),
          inactiveTrackColor: const Color(0xFF2A3350),
        ),
      ],
    );
  }

  // ── Food preference chips ─────────────────────────────────────────────────

  Widget _buildFoodPrefChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _foodPrefOptions.map((opt) {
        final selected = _foodPrefs.contains(opt.$1);
        return GestureDetector(
          onTap: () => setState(() {
            if (selected) {
              _foodPrefs.remove(opt.$1);
            } else {
              _foodPrefs.add(opt.$1);
            }
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0xFFFF8C00).withValues(alpha: 0.15)
                  : const Color(0xFF1A2035),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected
                    ? const Color(0xFFFF8C00)
                    : const Color(0xFF2176FF).withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(opt.$2,
                    size: 14,
                    color: selected
                        ? const Color(0xFFFF8C00)
                        : const Color(0xFF888888)),
                const SizedBox(width: 6),
                Text(
                  opt.$1,
                  style: TextStyle(
                    color: selected
                        ? const Color(0xFFFF8C00)
                        : const Color(0xFF888888),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── Generate button ───────────────────────────────────────────────────────

  Widget _buildGenerateButton() {
    return GestureDetector(
      onTap: _isLoading ? null : _generate,
      child: Container(
        width: double.infinity,
        height: 54,
        decoration: BoxDecoration(
          gradient: _isLoading
              ? LinearGradient(colors: [
                  const Color(0xFF2176FF).withValues(alpha: 0.4),
                  const Color(0xFF33A1FD).withValues(alpha: 0.4),
                ])
              : const LinearGradient(
                  colors: [Color(0xFF2176FF), Color(0xFF33A1FD)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: _isLoading
              ? []
              : [
                  BoxShadow(
                    color: const Color(0xFF2176FF).withValues(alpha: 0.4),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        child: Center(
          child: _isLoading
              ? const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    ),
                    SizedBox(width: 12),
                    Text('Generating…',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w700)),
                  ],
                )
              : const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.auto_awesome, color: Colors.white, size: 18),
                    SizedBox(width: 10),
                    Text('Generate Itinerary',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
        ),
      ),
    );
  }

  // ── Error banner ──────────────────────────────────────────────────────────

  Widget _buildErrorBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border:
            Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Colors.redAccent, size: 16),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _error!,
              style: const TextStyle(
                  color: Colors.redAccent, fontSize: 13, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  // ── Result section ────────────────────────────────────────────────────────

  Widget _buildResultSection() {
    return Column(
      key: _resultKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.check_circle_outline,
                color: Color(0xFF40C9A2), size: 16),
            const SizedBox(width: 8),
            const Text(
              'Your Itinerary',
              style: TextStyle(
                color: Color(0xFFFDFFFC),
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            // Share button
            GestureDetector(
              onTap: () => Share.share(
                ItineraryCard.buildShareText(_result!),
                subject: 'My Sri Lanka Itinerary — TravelLanka',
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF33A1FD).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFF33A1FD).withValues(alpha: 0.5),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.ios_share_outlined,
                        color: Color(0xFF33A1FD), size: 14),
                    SizedBox(width: 5),
                    Text(
                      'Share',
                      style: TextStyle(
                        color: Color(0xFF33A1FD),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            // Save button
            GestureDetector(
              onTap: _isSaving ? null : _save,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: const Color(0xFF40C9A2).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFF40C9A2).withValues(alpha: 0.6),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _isSaving
                        ? const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(
                                strokeWidth: 1.5,
                                color: Color(0xFF40C9A2)),
                          )
                        : const Icon(Icons.bookmark_add_outlined,
                            color: Color(0xFF40C9A2), size: 14),
                    const SizedBox(width: 6),
                    Text(
                      _isSaving ? 'Saving…' : 'Save Trip',
                      style: const TextStyle(
                        color: Color(0xFF40C9A2),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ItineraryCard(data: _result!),
      ],
    );
  }

  // ── Helper ────────────────────────────────────────────────────────────────

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2035),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
            color: const Color(0xFF2176FF).withValues(alpha: 0.25)),
      ),
      child: child,
    );
  }
}
