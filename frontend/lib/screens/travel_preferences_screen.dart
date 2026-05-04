import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../services/preferences_service.dart';

class TravelPreferencesScreen extends StatefulWidget {
  const TravelPreferencesScreen({super.key});

  @override
  State<TravelPreferencesScreen> createState() => _TravelPreferencesScreenState();
}

class _TravelPreferencesScreenState extends State<TravelPreferencesScreen> {
  late int _days;
  late TextEditingController _budgetController;
  late int _groupSize;
  late String _startLocation;
  late String _pace;
  late String _accommodation;
  late Set<String> _interests;
  late Set<String> _foodPrefs;
  late Set<String> _transportPrefs;
  late bool _returnToStart;

  bool _isSaving = false;

  static const _locations = [
    'Colombo', 'Kandy', 'Galle', 'Negombo', 'Jaffna', 'Anuradhapura',
    'Polonnaruwa', 'Sigiriya', 'Trincomalee', 'Batticaloa', 'Nuwara Eliya',
    'Ella', 'Mirissa', 'Unawatuna', 'Dambulla', 'Matara',
  ];

  static const _paceOptions = ['relaxed', 'moderate', 'packed'];
  static const _accommodationOptions = ['budget', 'mid-range', 'luxury'];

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
    final p = PreferencesService.instance.prefs;
    _days = p.days;
    _budgetController = TextEditingController(text: p.budgetLkr.toStringAsFixed(0));
    _groupSize = p.groupSize;
    _startLocation = p.startLocation;
    _pace = p.pace;
    _accommodation = p.accommodation;
    _interests = Set.from(p.interests);
    _foodPrefs = Set.from(p.foodPrefs);
    _transportPrefs = Set.from(p.transportPrefs);
    _returnToStart = p.returnToStart;
  }

  @override
  void dispose() {
    _budgetController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final budget = double.tryParse(_budgetController.text.replaceAll(',', ''));
    if (budget == null || budget <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid budget in LKR.')),
      );
      return;
    }
    setState(() => _isSaving = true);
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
    if (mounted) {
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Preferences saved!'),
          backgroundColor: Color(0xFF40C9A2),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: const Color(0xFF0E1320),
      appBar: AppBar(
        backgroundColor: const Color(0xFF141115),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF33A1FD), size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          loc.travelPreferences,
          style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _save,
            child: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF33A1FD)),
                  )
                : Text(loc.save, style: const TextStyle(color: Color(0xFF33A1FD), fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
        children: [
          _sectionLabel(loc.defaults_),
          const SizedBox(height: 12),
          _buildStartLocationRow(loc),
          const SizedBox(height: 14),
          _buildDaysRow(loc),
          const SizedBox(height: 14),
          _buildBudgetRow(loc),
          const SizedBox(height: 14),
          _buildGroupSizeRow(loc),
          const SizedBox(height: 22),
          _sectionLabel(loc.travelStyle),
          const SizedBox(height: 12),
          _buildPaceRow(loc),
          const SizedBox(height: 14),
          _buildAccommodationRow(loc),
          const SizedBox(height: 14),
          _buildReturnToggle(loc),
          const SizedBox(height: 22),
          _sectionLabel(loc.interests),
          const SizedBox(height: 12),
          _buildChipGrid(_interestOptions, _interests),
          const SizedBox(height: 22),
          _sectionLabel(loc.foodPreferences),
          const SizedBox(height: 12),
          _buildChipGrid(_foodPrefOptions, _foodPrefs),
          const SizedBox(height: 22),
          _sectionLabel(loc.transportPreferences),
          const SizedBox(height: 12),
          _buildChipGrid(_transportOptions, _transportPrefs),
        ],
      ),
    );
  }

  Widget _sectionLabel(String text) => Text(
        text.toUpperCase(),
        style: const TextStyle(
          color: Color(0xFF33A1FD),
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 1.2,
        ),
      );

  Widget _card(Widget child) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: const Color(0xFF1A2035),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
        ),
        child: child,
      );

  Widget _buildStartLocationRow(AppLocalizations loc) => _card(
        Row(
          children: [
            const Icon(Icons.location_on_outlined, color: Color(0xFF33A1FD), size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(loc.startLocation,
                  style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 13)),
            ),
            DropdownButton<String>(
              value: _startLocation,
              dropdownColor: const Color(0xFF1A2035),
              underline: const SizedBox(),
              style: const TextStyle(color: Color(0xFF33A1FD), fontSize: 13, fontWeight: FontWeight.w600),
              items: _locations
                  .map((l) => DropdownMenuItem(value: l, child: Text(l)))
                  .toList(),
              onChanged: (v) => setState(() => _startLocation = v!),
            ),
          ],
        ),
      );

  Widget _buildDaysRow(AppLocalizations loc) => _card(
        Row(
          children: [
            const Icon(Icons.calendar_today_outlined, color: Color(0xFF33A1FD), size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(loc.tripDuration,
                  style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 13)),
            ),
            _stepper(
              value: _days,
              min: 1,
              max: 14,
              onChanged: (v) => setState(() => _days = v),
              suffix: ' d',
            ),
          ],
        ),
      );

  Widget _buildBudgetRow(AppLocalizations loc) => _card(
        Row(
          children: [
            const Icon(Icons.account_balance_wallet_outlined, color: Color(0xFF33A1FD), size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(loc.budgetLkr,
                  style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 13)),
            ),
            SizedBox(
              width: 110,
              child: TextField(
                controller: _budgetController,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.right,
                style: const TextStyle(color: Color(0xFF33A1FD), fontSize: 13, fontWeight: FontWeight.w600),
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(vertical: 4),
                  border: InputBorder.none,
                  prefixText: 'LKR ',
                  prefixStyle: TextStyle(color: Color(0xFF555555), fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      );

  Widget _buildGroupSizeRow(AppLocalizations loc) => _card(
        Row(
          children: [
            const Icon(Icons.group_outlined, color: Color(0xFF33A1FD), size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(loc.groupSize,
                  style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 13)),
            ),
            _stepper(
              value: _groupSize,
              min: 1,
              max: 20,
              onChanged: (v) => setState(() => _groupSize = v),
            ),
          ],
        ),
      );

  Widget _buildPaceRow(AppLocalizations loc) => _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.speed_outlined, color: Color(0xFF33A1FD), size: 18),
                const SizedBox(width: 10),
                Text(loc.travelPace,
                    style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 13)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: _paceOptions.map((p) {
                final sel = _pace == p;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _pace = p),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: sel
                            ? const Color(0xFF2176FF).withValues(alpha: 0.2)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: sel
                              ? const Color(0xFF2176FF)
                              : const Color(0xFF333344),
                        ),
                      ),
                      child: Text(
                        p[0].toUpperCase() + p.substring(1),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: sel ? const Color(0xFF33A1FD) : const Color(0xFF888888),
                          fontSize: 12,
                          fontWeight: sel ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      );

  Widget _buildAccommodationRow(AppLocalizations loc) => _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.hotel_outlined, color: Color(0xFF33A1FD), size: 18),
                const SizedBox(width: 10),
                Text(loc.accommodation,
                    style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 13)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: _accommodationOptions.map((a) {
                final sel = _accommodation == a;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _accommodation = a),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: sel
                            ? const Color(0xFF40C9A2).withValues(alpha: 0.15)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: sel
                              ? const Color(0xFF40C9A2)
                              : const Color(0xFF333344),
                        ),
                      ),
                      child: Text(
                        a[0].toUpperCase() + a.substring(1),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: sel ? const Color(0xFF40C9A2) : const Color(0xFF888888),
                          fontSize: 12,
                          fontWeight: sel ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      );

  Widget _buildReturnToggle(AppLocalizations loc) => _card(
        Row(
          children: [
            const Icon(Icons.loop_outlined, color: Color(0xFF33A1FD), size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(loc.returnToStart,
                  style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 13)),
            ),
            Switch(
              value: _returnToStart,
              onChanged: (v) => setState(() => _returnToStart = v),
              activeThumbColor: const Color(0xFF33A1FD),
              activeTrackColor: const Color(0xFF2176FF).withValues(alpha: 0.4),
            ),
          ],
        ),
      );

  Widget _buildChipGrid(
    List<(String, IconData)> options,
    Set<String> selected,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map(((String, IconData) opt) {
        final label = opt.$1;
        final icon = opt.$2;
        final sel = selected.contains(label);
        return GestureDetector(
          onTap: () => setState(() {
            if (sel) {
              selected.remove(label);
            } else {
              selected.add(label);
            }
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: sel
                  ? const Color(0xFF2176FF).withValues(alpha: 0.2)
                  : const Color(0xFF1A2035),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: sel ? const Color(0xFF2176FF) : const Color(0xFF333344),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon,
                    size: 14,
                    color: sel ? const Color(0xFF33A1FD) : const Color(0xFF666666)),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: sel ? const Color(0xFF33A1FD) : const Color(0xFF888888),
                    fontSize: 12,
                    fontWeight: sel ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _stepper({
    required int value,
    required int min,
    required int max,
    required void Function(int) onChanged,
    String suffix = '',
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: value > min ? () => onChanged(value - 1) : null,
          child: Icon(Icons.remove_circle_outline,
              color: value > min ? const Color(0xFF33A1FD) : const Color(0xFF333344),
              size: 22),
        ),
        const SizedBox(width: 8),
        Text(
          '$value$suffix',
          style: const TextStyle(
              color: Color(0xFFFDFFFC), fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: value < max ? () => onChanged(value + 1) : null,
          child: Icon(Icons.add_circle_outline,
              color: value < max ? const Color(0xFF33A1FD) : const Color(0xFF333344),
              size: 22),
        ),
      ],
    );
  }
}
