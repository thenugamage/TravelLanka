import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../services/preferences_service.dart';
import 'chat_screen.dart';

// ── Step ID constants ─────────────────────────────────────────────────────────
const int _sTravelerType   = 0;
const int _sGroupType      = 1;
const int _sGroupSize      = 2;   // skipped for solo
const int _sDuration       = 3;
const int _sBudget         = 4;
const int _sStartLocation  = 5;
const int _sTripMode       = 16;  // destination-based vs journey-based
const int _sDestination    = 6;
const int _sReturnToStart  = 7;
const int _sEndLocation    = 8;   // skipped if _returnToStart
const int _sInterests      = 9;
const int _sTravelStyle    = 10;
const int _sAccommodation  = 11;
const int _sTransport      = 12;
const int _sVehicleDetails = 13;  // skipped unless 'Vehicle' selected
const int _sFood           = 14;
const int _sPlaceType      = 15;

// ── Budget input helpers ──────────────────────────────────────────────────────

String _insertCommas(String digits) {
  if (digits.isEmpty) return '';
  final buf = StringBuffer();
  final n = digits.length;
  for (var i = 0; i < n; i++) {
    if (i > 0 && (n - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return buf.toString();
}

// Formats a double as a comma-separated currency string, preserving cents.
String _formatBudget(double v) {
  final intPart = v.truncate();
  final cents = ((v - intPart) * 100).round();
  final intStr = intPart == 0 ? '0' : _insertCommas(intPart.toString());
  if (cents == 0) return intStr;
  return '$intStr.${cents.toString().padLeft(2, '0')}';
}

// Real-time currency formatter: thousand separators + up to 2 decimal places.
class _CurrencyFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text;
    final cursorPos = newValue.selection.baseOffset.clamp(0, text.length);

    // Extract only digits and the first '.'
    String intDigits = '';
    String decDigits = '';
    bool hasDecimal = false;
    for (int i = 0; i < text.length; i++) {
      final ch = text[i];
      final code = ch.codeUnitAt(0);
      if (code >= 48 && code <= 57) {   // '0'–'9'
        if (hasDecimal) {
          if (decDigits.length < 2) decDigits += ch;
        } else {
          intDigits += ch;
        }
      } else if (ch == '.' && !hasDecimal) {
        hasDecimal = true;
      }
    }

    if (intDigits.isEmpty && !hasDecimal) {
      return newValue.copyWith(
          text: '', selection: const TextSelection.collapsed(offset: 0));
    }

    // Strip spurious leading zeros (e.g. "007" → "7", but "0." stays "0.")
    intDigits = intDigits.replaceFirst(RegExp(r'^0+(?=\d)'), '');

    final formattedInt = intDigits.isEmpty ? '0' : _insertCommas(intDigits);
    final formatted = hasDecimal ? '$formattedInt.$decDigits' : formattedInt;

    // Cursor: count non-comma chars before cursor in the raw input text,
    // then walk the formatted string to find the same count.
    int rawBefore = 0;
    for (int i = 0; i < cursorPos; i++) {
      if (text[i] != ',') rawBefore++;
    }
    int newOffset = formatted.length;
    int seen = 0;
    for (int i = 0; i < formatted.length; i++) {
      if (seen == rawBefore) { newOffset = i; break; }
      if (formatted[i] != ',') seen++;
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(
          offset: newOffset.clamp(0, formatted.length)),
    );
  }
}

class TripOnboardingScreen extends StatefulWidget {
  const TripOnboardingScreen({super.key});

  @override
  State<TripOnboardingScreen> createState() => _TripOnboardingScreenState();
}

class _TripOnboardingScreenState extends State<TripOnboardingScreen>
    with TickerProviderStateMixin {

  // ── Navigation state ───────────────────────────────────────────────────────
  int _currentStep = _sTravelerType;
  bool _goingForward = true;

  // ── Preferences ────────────────────────────────────────────────────────────
  String _travelerType      = '';
  String _groupType         = '';
  int    _groupSize         = 2;
  int    _days              = 5;
  double _budgetLkr         = 0;
  String _startLocation     = '';          // no silent pre-selection
  String _tripMode          = '';          // 'destination' or 'journey'
  final Set<String> _destinationRegions = {};
  bool   _returnToStart     = true;
  String _endLocation       = '';
  final Set<String> _interests          = {};
  String _travelStyle       = 'moderate';
  final Set<String> _accommodationTypes = {};
  final Set<String> _transportPrefs     = {};
  String _vehicleType       = '';
  String _fuelType          = '';
  final Set<String> _foodPrefs          = {};
  final Set<String> _placeTypes         = {};  // multi-select: 'hidden', 'popular'

  // ── Location detection ─────────────────────────────────────────────────────
  bool _isDetectingLocation   = false;
  bool _locationDetected      = false;
  String _locationDetectedMsg = '';

  // ── Generation state ───────────────────────────────────────────────────────
  bool    _isGenerating    = false;
  String? _generationError;

  // ── Text controllers ───────────────────────────────────────────────────────
  late final TextEditingController _groupSizeCtrl;
  late final TextEditingController _daysCtrl;
  late final TextEditingController _budgetCtrl;

  // ── Animation controllers ──────────────────────────────────────────────────
  late AnimationController _loadingCtrl;
  late Animation<double>   _pulseAnim;

  // ── Constants ──────────────────────────────────────────────────────────────
  static const _locations = [
    'Colombo', 'Kandy', 'Galle', 'Negombo', 'Jaffna', 'Anuradhapura',
    'Polonnaruwa', 'Sigiriya', 'Trincomalee', 'Batticaloa', 'Nuwara Eliya',
    'Ella', 'Mirissa', 'Unawatuna', 'Dambulla', 'Matara',
  ];

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _groupSizeCtrl = TextEditingController(text: '$_groupSize');
    _daysCtrl      = TextEditingController(text: '$_days');
    _budgetCtrl    = TextEditingController(text: '');
    _loadingCtrl   = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.88, end: 1.12).animate(
      CurvedAnimation(parent: _loadingCtrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _groupSizeCtrl.dispose();
    _daysCtrl.dispose();
    _budgetCtrl.dispose();
    _loadingCtrl.dispose();
    super.dispose();
  }

  // ── Dynamic step list ──────────────────────────────────────────────────────

  List<int> get _visibleSteps {
    final s = <int>[_sTravelerType, _sGroupType];
    if (_groupType != 'solo') s.add(_sGroupSize);
    s.addAll([_sDuration, _sBudget, _sStartLocation, _sTripMode, _sDestination, _sReturnToStart]);
    if (!_returnToStart) s.add(_sEndLocation);
    s.addAll([_sInterests, _sTravelStyle, _sAccommodation, _sTransport]);
    if (_transportPrefs.contains('Vehicle')) s.add(_sVehicleDetails);
    s.addAll([_sFood, _sPlaceType]);
    return s;
  }

  int get _currentVisibleIndex => _visibleSteps.indexOf(_currentStep);
  int get _totalVisibleSteps   => _visibleSteps.length;

  // ── Derived values for API ─────────────────────────────────────────────────

  String get _derivedAccommodation {
    const luxury = {'Villa', 'Resort', 'Luxury Hotel'};
    const budget = {'Hostel', 'Camping'};
    if (_accommodationTypes.any(luxury.contains)) return 'luxury';
    if (_accommodationTypes.isNotEmpty &&
        _accommodationTypes.every(budget.contains)) { return 'budget'; }
    return 'mid-range';
  }

  List<String> get _apiTransportPrefs =>
      _transportPrefs.map((t) => t == 'Vehicle' ? 'Private Car' : t).toList();

  // ── Validation ─────────────────────────────────────────────────────────────

  bool get _canGoNext {
    switch (_currentStep) {
      case _sTravelerType:   return _travelerType.isNotEmpty;
      case _sGroupType:      return _groupType.isNotEmpty;
      case _sStartLocation:  return _startLocation.isNotEmpty;
      case _sTripMode:       return _tripMode.isNotEmpty;
      case _sDestination:    return _destinationRegions.isNotEmpty;
      case _sEndLocation:    return _endLocation.isNotEmpty;
      case _sInterests:      return _interests.isNotEmpty;
      case _sBudget:         return _budgetLkr > 0;
      case _sAccommodation:  return _accommodationTypes.isNotEmpty;
      case _sVehicleDetails: return _vehicleType.isNotEmpty;
      case _sFood:           return _foodPrefs.isNotEmpty;
      case _sPlaceType:      return _placeTypes.isNotEmpty;
      default:               return true;
    }
  }

  String get _validationMsg {
    switch (_currentStep) {
      case _sTravelerType:   return 'Please select your traveler type.';
      case _sGroupType:      return 'Please select who you\'re travelling with.';
      case _sStartLocation:  return 'Please select your starting city.';
      case _sTripMode:       return 'Please select how you would like to start your trip.';
      case _sDestination:    return 'Select at least one destination region.';
      case _sEndLocation:    return 'Please select where your trip will end.';
      case _sInterests:      return 'Select at least one interest.';
      case _sBudget:         return 'Please enter a budget greater than zero.';
      case _sAccommodation:  return 'Select at least one accommodation type.';
      case _sVehicleDetails: return 'Please select a vehicle type to continue.';
      case _sFood:           return 'Select at least one food preference.';
      case _sPlaceType:      return 'Select at least one option.';
      default:               return 'Please complete this step.';
    }
  }

  // Steps that are preference-only and not strictly required by the CSP engine
  static const _kSkippableSteps = {
    _sInterests, _sTravelStyle, _sAccommodation,
    _sTransport, _sVehicleDetails, _sFood,
  };

  bool get _canSkip => _kSkippableSteps.contains(_currentStep);

  void _skipStep() {
    final idx = _currentVisibleIndex;
    if (idx == _totalVisibleSteps - 1) {
      _generateAndLaunch();
      return;
    }
    setState(() {
      _goingForward = true;
      _currentStep  = _visibleSteps[idx + 1];
    });
  }

  // ── Navigation ─────────────────────────────────────────────────────────────

  void _goNext() {
    // Flush text-field values before validation
    _flushTextControllers();
    if (!_canGoNext) {
      _showHint(_validationMsg);
      return;
    }
    final idx = _currentVisibleIndex;
    if (idx == _totalVisibleSteps - 1) {
      _generateAndLaunch();
      return;
    }
    setState(() {
      _goingForward = true;
      _currentStep  = _visibleSteps[idx + 1];
    });
  }

  void _goPrev() {
    final idx = _currentVisibleIndex;
    if (idx == 0) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _goingForward = false;
      _currentStep  = _visibleSteps[idx - 1];
    });
  }

  void _flushTextControllers() {
    final gs = int.tryParse(_groupSizeCtrl.text.trim()) ?? _groupSize;
    _groupSize = gs.clamp(2, 99);
    final d = int.tryParse(_daysCtrl.text.trim()) ?? _days;
    _days = d.clamp(1, 60);
    final bText = _budgetCtrl.text.replaceAll(',', '').trim();
    if (bText.isNotEmpty) {
      final b = double.tryParse(bText) ?? _budgetLkr;
      _budgetLkr = b.clamp(0, 99000000);
      _budgetCtrl.text = _formatBudget(_budgetLkr);
    }
    _groupSizeCtrl.text = '$_groupSize';
    _daysCtrl.text      = '$_days';
  }

  void _showHint(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: Colors.white, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              msg,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
        ],
      ),
      backgroundColor: const Color(0xFFD98B5A),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      duration: const Duration(seconds: 2),
    ));
  }

  // ── CSP generation ─────────────────────────────────────────────────────────

  Future<void> _generateAndLaunch() async {
    _flushTextControllers();
    setState(() { _isGenerating = true; _generationError = null; });

    try {
      await PreferencesService.instance.save(TravelPrefs(
        startLocation:  _startLocation,
        days:           _days,
        budgetLkr:      _budgetLkr,
        groupSize:      _groupType == 'solo' ? 1 : _groupSize,
        pace:           _travelStyle,
        accommodation:  _derivedAccommodation,
        interests:      _interests.toList(),
        foodPrefs:      _foodPrefs.toList(),
        transportPrefs: _apiTransportPrefs,
        returnToStart:  _returnToStart,
      ));

      final raw = await ApiService.generateItinerary({
        'days':                  _days,
        'budget_lkr':            _budgetLkr,
        'group_size':            _groupType == 'solo' ? 1 : _groupSize,
        'start_location':        _startLocation,
        'end_location':          _returnToStart ? null : _endLocation,
        'travel_pace':           _travelStyle,
        'accommodation_type':    _derivedAccommodation,
        'interests':             _interests.toList(),
        'food_preferences':      _foodPrefs.toList(),
        'transport_preferences': _apiTransportPrefs,
        'already_at_start':      _tripMode == 'destination',
        'return_to_start':       _returnToStart,
      });

      final itinerary  = _normalise(raw);
      final placeList  = _placeTypes.toList();
      final regionList = _destinationRegions.take(3).join(', ');
      final userProfile = {
        'days':               _days,
        'budget_lkr':         _budgetLkr,
        'group_size':         _groupType == 'solo' ? 1 : _groupSize,
        'interests':          _interests.toList(),
        'start_location':     _startLocation,
        'traveler_type':      _travelerType,
        'group_type':         _groupType,
        'accommodation_type': _derivedAccommodation,
        'accommodation_types': _accommodationTypes.toList(),
        'travel_style':       _travelStyle,
        'destination_regions': _destinationRegions.toList(),
        'return_to_start':    _returnToStart,
        'end_location':       _returnToStart ? null : _endLocation,
        'vehicle_type':       _vehicleType.isNotEmpty ? _vehicleType : null,
        'fuel_type':          _fuelType.isNotEmpty ? _fuelType : null,
        'place_types':        placeList,
        'food_preferences':   _foodPrefs.toList(),
      };

      if (!mounted) return;

      final interestList = _interests.take(3).join(', ');
      final dest = regionList.isNotEmpty ? 'covering $regionList' : '';
      final welcomeMsg =
          "Hi! 🎉 I've built your personalized $_days-day Sri Lanka itinerary "
          "starting from $_startLocation${dest.isNotEmpty ? ', $dest' : ''}.\n\n"
          "Optimized around: $interestList${_interests.length > 3 ? ' & more' : ''}.\n\n"
          "You can ask me to:\n"
          "• Change destinations or add stops\n"
          "• Adjust budget or accommodation\n"
          "• Add or remove activities\n"
          "• Modify transport or food preferences\n\n"
          "What would you like to refine?";

      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 550),
          pageBuilder: (context, animation, secondaryAnimation) => ChatScreen(
            initialItinerary:     itinerary,
            initialUserProfile:   userProfile,
            initialWelcomeMessage: welcomeMsg,
          ),
          transitionsBuilder: (_, animation, secondaryAnim, child) =>
              FadeTransition(
                opacity: CurvedAnimation(parent: animation, curve: Curves.easeIn),
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.04),
                    end: Offset.zero,
                  ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOut)),
                  child: child,
                ),
              ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _generationError = e.message);
    } catch (_) {
      if (mounted) setState(() => _generationError = 'Connection error. Please check your network.');
    }
  }

  Map<String, dynamic> _normalise(Map<String, dynamic> raw) {
    final days = (raw['days'] as List?)
        ?.map((d) => Map<String, dynamic>.from(d as Map))
        .toList();
    final breakdown = raw['cost_breakdown'] as Map<String, dynamic>?;
    return {
      'days':                  days ?? [],
      'legs':                  raw['legs'] ?? [],
      'total_cost_lkr':        raw['total_cost_lkr'],
      'remaining_budget_lkr':  raw['remaining_budget_lkr'],
      'cost_breakdown': breakdown == null ? null : {
        'hotel_lkr':      breakdown['hotel_lkr'],
        'food_lkr':       breakdown['food_lkr'],
        'activities_lkr': breakdown['activities_lkr'],
        'transport_lkr':  breakdown['transport_lkr'],
      },
      'feedback': raw['feedback'],
    };
  }

  // ── Dynamic text ───────────────────────────────────────────────────────────

  String get _motivText {
    final idx = _currentVisibleIndex + 1;
    final total = _totalVisibleSteps;
    final rem = total - idx;
    switch (_currentStep) {
      case _sTravelerType:   return "Let's create your perfect Sri Lanka experience ✈️";
      case _sGroupType:      return "Great! Tell us about your travel group";
      case _sGroupSize:      return "Perfect — who's joining the adventure?";
      case _sDuration:       return "How long is your dream trip?";
      case _sBudget:         return "$rem more steps until your personalized itinerary";
      case _sStartLocation:  return "Where does your journey begin?";
      case _sTripMode:       return "How you start shapes the whole experience...";
      case _sDestination:    return "Where are you dreaming of exploring?";
      case _sReturnToStart:  return "Planning your journey's end";
      case _sEndLocation:    return "Where will your adventure conclude?";
      case _sInterests:      return "What experiences excite you most?";
      case _sTravelStyle:    return "Your AI planner is learning your travel style...";
      case _sAccommodation:  return "Building your perfect experience...";
      case _sTransport:      return "How will you explore Sri Lanka?";
      case _sVehicleDetails: return "Tell us about your vehicle";
      case _sFood:           return "2 more steps — your itinerary is almost ready!";
      case _sPlaceType:      return "Final step! Generating your dream trip next...";
      default:               return "Building your perfect Sri Lanka experience...";
    }
  }

  String get _stepTitle {
    switch (_currentStep) {
      case _sTravelerType:   return "Tourist or local traveler?";
      case _sGroupType:      return "Who are you travelling with?";
      case _sGroupSize:      return "How many travellers?";
      case _sDuration:       return "How many days?";
      case _sBudget:         return "What's your total budget?";
      case _sStartLocation:  return "Where are you starting from?";
      case _sTripMode:       return "How would you like to start your trip?";
      case _sDestination:    return "Where do you want to explore?";
      case _sReturnToStart:  return "Return to your starting point?";
      case _sEndLocation:    return "Where will the trip end?";
      case _sInterests:      return "What do you love to experience?";
      case _sTravelStyle:    return "How do you like to travel?";
      case _sAccommodation:  return "Where do you prefer to stay?";
      case _sTransport:      return "How will you get around?";
      case _sVehicleDetails: return "Vehicle details";
      case _sFood:           return "What food interests you?";
      case _sPlaceType:      return "Hidden gems or popular spots?";
      default:               return "";
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_isGenerating) return _buildGeneratingScreen();

    return Scaffold(
      backgroundColor: const Color(0xFF0E1320),
      body: Stack(
        children: [
          _buildBg(),
          SafeArea(
            child: Column(
              children: [
                _buildTopBar(),
                _buildProgressSegments(),
                _buildMotivText(),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 320),
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: Offset(_goingForward ? 0.22 : -0.22, 0),
                          end: Offset.zero,
                        ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey(_currentStep),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: _buildStepContent(_currentStep),
                      ),
                    ),
                  ),
                ),
                _buildNextBtn(),
                if (_canSkip) _buildSkipBtn(),
                _buildBackBtn(),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBg() => Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/questioneris-bg.png', fit: BoxFit.cover),
          Container(color: const Color(0x77000000)),
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x44E0ECFF), Color(0x7733A1FD)],
                stops: [0.5, 1.0],
              ),
            ),
          ),
        ],
      );

  // ── Top bar ────────────────────────────────────────────────────────────────

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Plan Your Trip',
              style: TextStyle(color: Color(0xFF000000), fontSize: 15, fontWeight: FontWeight.w700)),
          Text(
            'Step ${_currentVisibleIndex + 1} of $_totalVisibleSteps',
            style: const TextStyle(color: Color(0xFF333333), fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ])),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFF1A4DAB),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF2176FF)),
          ),
          child: const Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.auto_awesome, color: Colors.white, size: 12),
            SizedBox(width: 4),
            Text('AI Powered',
                style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
          ]),
        ),
      ]),
    );
  }

  // ── Progress bar ───────────────────────────────────────────────────────────

  Widget _buildProgressSegments() {
    final total   = _totalVisibleSteps;
    final current = _currentVisibleIndex;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Row(
        children: List.generate(total, (i) {
          final done = i < current;
          final cur  = i == current;
          return Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: 3,
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: done ? const Color(0xFF40C9A2) : cur ? const Color(0xFF2176FF) : const Color(0xFF252D40),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ── Motivational text ──────────────────────────────────────────────────────

  Widget _buildMotivText() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        child: Column(
          key: ValueKey('mt_$_currentStep'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_motivText,
                style: const TextStyle(
                    color: Color(0xFFFFFFFF), fontSize: 17,
                    fontWeight: FontWeight.w800, letterSpacing: 0.2)),
            const SizedBox(height: 5),
            Text(_stepTitle,
                style: const TextStyle(
                    color: Color(0xFF000000), fontSize: 20,
                    fontWeight: FontWeight.w800, height: 1.2)),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  // ── Step router ────────────────────────────────────────────────────────────

  Widget _buildStepContent(int step) {
    switch (step) {
      case _sTravelerType:   return _stepTravelerType();
      case _sGroupType:      return _stepGroupType();
      case _sGroupSize:      return _stepGroupSize();
      case _sDuration:       return _stepDuration();
      case _sBudget:         return _stepBudget();
      case _sStartLocation:  return _stepStartLocation();
      case _sTripMode:       return _stepTripMode();
      case _sDestination:    return _stepDestination();
      case _sReturnToStart:  return _stepReturnToStart();
      case _sEndLocation:    return _stepEndLocation();
      case _sInterests:      return _stepInterests();
      case _sTravelStyle:    return _stepTravelStyle();
      case _sAccommodation:  return _stepAccommodation();
      case _sTransport:      return _stepTransport();
      case _sVehicleDetails: return _stepVehicleDetails();
      case _sFood:           return _stepFood();
      case _sPlaceType:      return _stepPlaceType();
      default:               return const SizedBox.shrink();
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 0 — Traveler Type
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _stepTravelerType() => Column(children: [
    _largeTile(
      emoji: '✈️', title: 'International Tourist',
      subtitle: 'Visiting Sri Lanka from abroad',
      selected: _travelerType == 'tourist',
      accentColor: const Color(0xFF2176FF),
      bgGradient: const [Color(0xFF1A2A5E), Color(0xFF0D1433)],
      onTap: () => setState(() => _travelerType = 'tourist'),
    ),
    const SizedBox(height: 14),
    _largeTile(
      emoji: '🌴', title: 'Local Traveler',
      subtitle: 'Planning a trip within Sri Lanka',
      selected: _travelerType == 'local',
      accentColor: const Color(0xFF40C9A2),
      bgGradient: const [Color(0xFF0C2A1A), Color(0xFF061510)],
      onTap: () => setState(() => _travelerType = 'local'),
    ),
    const SizedBox(height: 24),
  ]);

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 1 — Group Type
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _stepGroupType() {
    const opts = [
      ('solo',    '🧳', 'Solo',   'Just me'),
      ('couple',  '💑', 'Couple', 'Two of us'),
      ('friends', '👫', 'Friends','Group trip'),
      ('family',  '👨‍👩‍👧‍👦', 'Family', 'All ages'),
    ];
    return Column(children: [
      Row(children: [
        Expanded(child: _groupTile(opts[0])),
        const SizedBox(width: 12),
        Expanded(child: _groupTile(opts[1])),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: _groupTile(opts[2])),
        const SizedBox(width: 12),
        Expanded(child: _groupTile(opts[3])),
      ]),
      const SizedBox(height: 24),
    ]);
  }

  Widget _groupTile((String, String, String, String) o) {
    final sel = _groupType == o.$1;
    return GestureDetector(
      onTap: () => setState(() {
        _groupType = o.$1;
        if (o.$1 == 'solo') { _groupSize = 1; _groupSizeCtrl.text = '1'; }
      }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 116,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: sel ? const LinearGradient(
            colors: [Color(0xFF1A2A5E), Color(0xFF0D1433)],
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ) : null,
          color: sel ? null : const Color(0xFF1A2035),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: sel ? const Color(0xFF2176FF) : const Color(0xFF252D40),
            width: sel ? 1.5 : 1,
          ),
          boxShadow: sel ? [BoxShadow(
            color: const Color(0xFF2176FF).withValues(alpha: 0.22),
            blurRadius: 14, offset: const Offset(0, 4),
          )] : [],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(o.$2, style: const TextStyle(fontSize: 26)),
          const Spacer(),
          Text(o.$3, style: TextStyle(
            color: sel ? const Color(0xFFFDFFFC) : const Color(0xFFBBBBBB),
            fontSize: 13, fontWeight: FontWeight.w700,
          )),
          const SizedBox(height: 2),
          Text(o.$4, style: TextStyle(
            color: sel ? const Color(0xFF8AABDD) : const Color(0xFF555555),
            fontSize: 10,
          )),
        ]),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 2 — Group Size (improved: text input + stepper)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _stepGroupSize() {
    return Column(children: [
      Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: const Color(0xFF1A2035),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.30)),
        ),
        child: Column(children: [
          const Text('🧑‍🤝‍🧑', style: TextStyle(fontSize: 44)),
          const SizedBox(height: 20),
          // Stepper row
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _circleBtn(Icons.remove, _groupSize > 2 ? () {
              setState(() { _groupSize--; _groupSizeCtrl.text = '$_groupSize'; });
            } : null),
            const SizedBox(width: 16),
            // Editable number field
            SizedBox(
              width: 90,
              child: TextField(
                controller: _groupSizeCtrl,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(
                    color: Color(0xFFFDFFFC), fontSize: 40,
                    fontWeight: FontWeight.w800),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: const Color(0xFF2176FF).withValues(alpha: 0.30)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFF33A1FD), width: 1.5),
                  ),
                  filled: true,
                  fillColor: const Color(0xFF141E30),
                  contentPadding: const EdgeInsets.symmetric(vertical: 6),
                ),
                onChanged: (v) {
                  final n = int.tryParse(v);
                  if (n != null && n >= 2) setState(() => _groupSize = n);
                },
              ),
            ),
            const SizedBox(width: 16),
            _circleBtn(Icons.add, () {
              setState(() { _groupSize++; _groupSizeCtrl.text = '$_groupSize'; });
            }),
          ]),
          const SizedBox(height: 12),
          Text(
            '$_groupSize ${_groupSize == 1 ? 'traveller' : 'travellers'}',
            style: const TextStyle(color: Color(0xFF888888), fontSize: 14),
          ),
          const SizedBox(height: 6),
          const Text(
            'You can type any number directly',
            style: TextStyle(color: Color(0xFF555566), fontSize: 11),
          ),
        ]),
      ),
      const SizedBox(height: 24),
    ]);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 3 — Duration (improved: text + slider + visual blocks, >14 days)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _stepDuration() {
    final displayDays = _days.clamp(1, 60);
    return Column(children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF1A2035),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.30)),
        ),
        child: Column(children: [
          // Large editable number
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Text('🗓️', style: TextStyle(fontSize: 28)),
            const SizedBox(width: 12),
            SizedBox(
              width: 80,
              child: TextField(
                controller: _daysCtrl,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                style: const TextStyle(
                    color: Color(0xFFFDFFFC), fontSize: 44,
                    fontWeight: FontWeight.w800),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: const Color(0xFF2176FF).withValues(alpha: 0.30)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFF33A1FD), width: 1.5),
                  ),
                  filled: true,
                  fillColor: const Color(0xFF141E30),
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                ),
                onChanged: (v) {
                  final n = int.tryParse(v);
                  if (n != null && n >= 1) setState(() => _days = n.clamp(1, 60));
                },
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                _days == 1 ? 'day' : 'days',
                style: const TextStyle(
                    color: Color(0xFF33A1FD), fontSize: 18, fontWeight: FontWeight.w600),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          // Slider (1-30)
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor:   const Color(0xFF2176FF),
              inactiveTrackColor: const Color(0xFF2176FF).withValues(alpha: 0.20),
              thumbColor:         const Color(0xFF33A1FD),
              overlayColor:       const Color(0xFF2176FF).withValues(alpha: 0.15),
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
            ),
            child: Slider(
              value: displayDays.clamp(1, 30).toDouble(),
              min: 1, max: 30, divisions: 29,
              onChanged: (v) {
                setState(() { _days = v.round(); _daysCtrl.text = '$_days'; });
              },
            ),
          ),
          const SizedBox(height: 8),
          // Visual blocks for up to 30 days
          Wrap(
            spacing: 5, runSpacing: 5,
            children: List.generate(30, (i) {
              final active = i < _days;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: 16, height: 16,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  color: active ? const Color(0xFF2176FF) : const Color(0xFF252D40),
                  boxShadow: active ? [BoxShadow(
                    color: const Color(0xFF2176FF).withValues(alpha: 0.35), blurRadius: 4,
                  )] : [],
                ),
                child: Center(child: Text(
                  '${i + 1}',
                  style: TextStyle(
                    color: active ? Colors.white : const Color(0xFF444455),
                    fontSize: 7, fontWeight: FontWeight.w700,
                  ),
                )),
              );
            }),
          ),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: const [
            Text('1 day',  style: TextStyle(color: Color(0xFF555555), fontSize: 10)),
            Text('30 days', style: TextStyle(color: Color(0xFF555555), fontSize: 10)),
          ]),
          const SizedBox(height: 4),
          const Text(
            'Type any value for longer trips',
            style: TextStyle(color: Color(0xFF444466), fontSize: 10),
          ),
        ]),
      ),
      const SizedBox(height: 24),
    ]);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 4 — Budget (improved: text field + slider + presets)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _stepBudget() {
    const presets = [
      (5000.0,   'LKR 5K',   'Day trip'),
      (15000.0,  'LKR 15K',  'Weekend'),
      (30000.0,  'LKR 30K',  'Short trip'),
      (75000.0,  'LKR 75K',  'Week away'),
      (150000.0, 'LKR 150K', 'Extended'),
      (400000.0, 'LKR 400K', 'Long journey'),
    ];
    return Column(children: [
      // Display card
      Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF1A2A5E), Color(0xFF0D1433)]),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.50)),
          boxShadow: [BoxShadow(
            color: const Color(0xFF2176FF).withValues(alpha: 0.14), blurRadius: 20,
          )],
        ),
        child: Column(children: [
          const Text('TOTAL BUDGET',
              style: TextStyle(color: Color(0xFF33A1FD), fontSize: 10,
                  fontWeight: FontWeight.w700, letterSpacing: 1.5)),
          const SizedBox(height: 10),
          // Editable budget field with placeholder hint
          Row(children: [
            const Text('LKR ', style: TextStyle(color: Color(0xFF33A1FD), fontSize: 16, fontWeight: FontWeight.w600)),
            Expanded(
              child: TextField(
                controller: _budgetCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                textAlign: TextAlign.center,
                inputFormatters: [_CurrencyFormatter()],
                style: const TextStyle(
                    color: Color(0xFFFDFFFC), fontSize: 28, fontWeight: FontWeight.w800),
                decoration: InputDecoration(
                  hintText: 'Tap to enter your budget',
                  hintStyle: TextStyle(
                    color: const Color(0xFF33A1FD).withValues(alpha: 0.38),
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                  ),
                  border: InputBorder.none,
                  enabledBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: const Color(0xFF2176FF).withValues(alpha: 0.40)),
                  ),
                  focusedBorder: const UnderlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFF33A1FD), width: 2),
                  ),
                  contentPadding: EdgeInsets.zero,
                  isDense: true,
                ),
                onChanged: (v) {
                  final raw = v.replaceAll(',', '');
                  final n = raw.isEmpty ? 0.0 : (double.tryParse(raw) ?? _budgetLkr);
                  setState(() { _budgetLkr = n.clamp(0, 99000000); });
                },
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.edit_outlined, color: Color(0xFF33A1FD), size: 15),
          ]),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF2176FF).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.20)),
            ),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.touch_app_outlined, color: Color(0xFF555577), size: 13),
              SizedBox(width: 5),
              Text(
                'Tap the number above to type any amount',
                style: TextStyle(color: Color(0xFF6677AA), fontSize: 11),
              ),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 20),
      // Presets header
      const Align(
        alignment: Alignment.centerLeft,
        child: Text(
          'Quick suggestions',
          style: TextStyle(
            color: Color(0xFF555577), fontSize: 11,
            fontWeight: FontWeight.w600, letterSpacing: 0.3,
          ),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8, runSpacing: 8, alignment: WrapAlignment.start,
        children: presets.map((r) {
          final sel = (_budgetLkr - r.$1).abs() < 1;
          return GestureDetector(
            onTap: () => setState(() {
              _budgetLkr = r.$1;
              _budgetCtrl.text = _formatBudget(r.$1);
            }),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 170),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: sel ? const Color(0xFF2176FF).withValues(alpha: 0.28) : const Color(0xFF141E2A),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: sel ? const Color(0xFF2176FF) : const Color(0xFF2E3A50),
                  width: sel ? 2.0 : 1,
                ),
                boxShadow: sel ? [BoxShadow(color: const Color(0xFF2176FF).withValues(alpha: 0.40), blurRadius: 14, spreadRadius: 1)] : [],
              ),
              child: Column(children: [
                Text(r.$2, style: TextStyle(
                  color: sel ? const Color(0xFF33A1FD) : const Color(0xFFCCCCCC),
                  fontSize: 12, fontWeight: FontWeight.w700,
                )),
                Text(r.$3, style: TextStyle(
                  color: sel ? const Color(0xFF8AABDD) : const Color(0xFF555555),
                  fontSize: 10,
                )),
              ]),
            ),
          );
        }).toList(),
      ),
      const SizedBox(height: 24),
    ]);
  }

  String _fmtBudget(double v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
    if (v >= 1000) return '${(v / 1000).round()}K';
    return v.round().toString();
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 5 — Start Location (no auto-select, explicit detection feedback)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _stepStartLocation() {
    return Column(children: [
      // Location detection button
      GestureDetector(
        onTap: _isDetectingLocation ? null : _detectLocation,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(
            color: _locationDetected
                ? const Color(0xFF1A3530)
                : const Color(0xFF141E2A),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _locationDetected
                  ? const Color(0xFF40C9A2)
                  : const Color(0xFF40C9A2).withValues(alpha: 0.65),
              width: _locationDetected ? 1.5 : 1.2,
            ),
          ),
          child: Row(children: [
            if (_isDetectingLocation)
              const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(color: Color(0xFF40C9A2), strokeWidth: 2))
            else if (_locationDetected)
              const Icon(Icons.check_circle, color: Color(0xFF40C9A2), size: 18)
            else
              const Icon(Icons.my_location, color: Color(0xFF40C9A2), size: 18),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                _isDetectingLocation
                    ? 'Detecting your location...'
                    : _locationDetected
                        ? 'Location detected!'
                        : 'Use my current location',
                style: const TextStyle(
                    color: Color(0xFF40C9A2), fontSize: 13, fontWeight: FontWeight.w600),
              ),
              if (_locationDetectedMsg.isNotEmpty)
                Text(_locationDetectedMsg,
                    style: const TextStyle(color: Color(0xFF40C9A2), fontSize: 11)),
            ])),
          ]),
        ),
      ),
      const SizedBox(height: 10),
      if (_startLocation.isEmpty)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFF141E2A),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.55)),
          ),
          child: const Text(
            'No location selected yet — tap above or pick a city below',
            style: TextStyle(color: Color(0xFFAABBCC), fontSize: 11),
            textAlign: TextAlign.center,
          ),
        ),
      const SizedBox(height: 10),
      // City grid
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 2.9,
        ),
        itemCount: _locations.length,
        itemBuilder: (_, i) {
          final loc = _locations[i];
          final sel = _startLocation == loc;
          return GestureDetector(
            onTap: () => setState(() {
              _startLocation = loc;
              _locationDetected = false;
              _locationDetectedMsg = '';
            }),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 170),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: sel ? const Color(0xFF1A3060) : const Color(0xFF141E2A),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: sel ? const Color(0xFF2176FF) : const Color(0xFF2E3A50),
                  width: sel ? 1.5 : 1,
                ),
              ),
              child: Row(children: [
                Icon(
                  sel ? Icons.location_on : Icons.location_on_outlined,
                  color: sel ? const Color(0xFF33A1FD) : const Color(0xFF7A8FAA), size: 14,
                ),
                const SizedBox(width: 6),
                Expanded(child: Text(loc,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: sel ? const Color(0xFFFDFFFC) : const Color(0xFFDDDDDD),
                      fontSize: 12, fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                    ))),
              ]),
            ),
          );
        },
      ),
      const SizedBox(height: 24),
    ]);
  }

  Future<void> _detectLocation() async {
    setState(() { _isDetectingLocation = true; _locationDetected = false; _locationDetectedMsg = ''; });
    final loc = await LocationService.instance.getCurrentLocation();
    if (!mounted) return;
    if (loc.hasLocation && loc.nearestPlace != null) {
      final match = _locations.firstWhere(
        (l) => l.toLowerCase() == loc.nearestPlace!.toLowerCase(),
        orElse: () => _locations.first,
      );
      setState(() {
        _startLocation      = match;
        _isDetectingLocation = false;
        _locationDetected   = true;
        _locationDetectedMsg = 'Set to $match';
      });
    } else {
      setState(() { _isDetectingLocation = false; _locationDetected = false; });
      if (mounted && loc.error != null) {
        _showHint(loc.error!);
      }
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 5b — Trip Mode
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _stepTripMode() => Column(children: [
    _largeTile(
      emoji: '📍',
      title: 'Start exploring $_startLocation immediately',
      subtitle: 'Day 1 begins in $_startLocation — no travel planning to get there',
      selected: _tripMode == 'destination',
      accentColor: const Color(0xFF40C9A2),
      bgGradient: const [Color(0xFF0C2A1A), Color(0xFF061510)],
      onTap: () => setState(() => _tripMode = 'destination'),
    ),
    const SizedBox(height: 14),
    _largeTile(
      emoji: '🚌',
      title: 'Plan the journey from $_startLocation',
      subtitle: 'Include stops, hotels, and activities along the route to the destination',
      selected: _tripMode == 'journey',
      accentColor: const Color(0xFF2176FF),
      bgGradient: const [Color(0xFF1A2A5E), Color(0xFF0D1433)],
      onTap: () => setState(() => _tripMode = 'journey'),
    ),
    const SizedBox(height: 24),
  ]);

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 6 — Destination Regions
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _stepDestination() {
    const regions = [
      ('Cultural Triangle', '🏛️', 'Sigiriya, Dambulla, Polonnaruwa', Color(0xFFE040FB)),
      ('Hill Country',      '🌿', 'Kandy, Ella, Nuwara Eliya',        Color(0xFF40C9A2)),
      ('South Coast',       '🏖️', 'Galle, Mirissa, Unawatuna',        Color(0xFF2176FF)),
      ('East Coast',        '🌊', 'Trincomalee, Arugam Bay',           Color(0xFF33A1FD)),
      ('North Sri Lanka',   '🌴', 'Jaffna, Mannar, Vavuniya',         Color(0xFFFFBE0B)),
      ('West Coast',        '🏙️', 'Colombo, Negombo, Kalutara',       Color(0xFF888888)),
      ('Wildlife Zones',    '🐘', 'Yala, Udawalawe, Wilpattu',        Color(0xFFFF8C42)),
      ('Highlands & Peaks', '⛰️', 'Horton Plains, Adam\'s Peak',      Color(0xFF40C9A2)),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFF141E2A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF2E3A50)),
        ),
        child: const Text(
          'Select all regions you\'d like to visit',
          style: TextStyle(color: Color(0xFFDDDDDD), fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      const SizedBox(height: 12),
      ...regions.map((r) {
        final sel = _destinationRegions.contains(r.$1);
        return GestureDetector(
          onTap: () => setState(() {
            sel ? _destinationRegions.remove(r.$1) : _destinationRegions.add(r.$1);
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: sel ? r.$4.withValues(alpha: 0.28) : const Color(0xFF141E2A),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: sel ? r.$4 : const Color(0xFF2E3A50), width: sel ? 2.0 : 1,
              ),
              boxShadow: sel ? [BoxShadow(color: r.$4.withValues(alpha: 0.35), blurRadius: 14, spreadRadius: 1)] : [],
            ),
            child: Row(children: [
              Text(r.$2, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.$1, style: TextStyle(
                  color: sel ? const Color(0xFFFFFFFF) : const Color(0xFFCCCCCC),
                  fontSize: 13, fontWeight: FontWeight.w700,
                )),
                const SizedBox(height: 2),
                Text(r.$3, style: TextStyle(
                  color: sel ? r.$4 : const Color(0xFF7A8899),
                  fontSize: 11, fontWeight: sel ? FontWeight.w600 : FontWeight.normal,
                )),
              ])),
              _checkCircle(sel, r.$4),
            ]),
          ),
        );
      }),
      const SizedBox(height: 24),
    ]);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 7 — Return to Start
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _stepReturnToStart() => Column(children: [
    _largeTile(
      emoji: '🔄',
      title: 'Yes, return to start',
      subtitle: 'Trip ends back at $_startLocation',
      selected: _returnToStart,
      accentColor: const Color(0xFF40C9A2),
      bgGradient: const [Color(0xFF0C2A1A), Color(0xFF061510)],
      onTap: () => setState(() => _returnToStart = true),
    ),
    const SizedBox(height: 14),
    _largeTile(
      emoji: '🗺️',
      title: 'No, continue to a new destination',
      subtitle: 'I\'ll choose where the trip ends',
      selected: !_returnToStart,
      accentColor: const Color(0xFF2176FF),
      bgGradient: const [Color(0xFF1A2A5E), Color(0xFF0D1433)],
      onTap: () => setState(() => _returnToStart = false),
    ),
    const SizedBox(height: 24),
  ]);

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 8 — End Location (conditional)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _stepEndLocation() {
    final filtered = _locations.where((l) => l != _startLocation).toList();
    return Column(children: [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF2176FF).withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.25)),
        ),
        child: Row(children: [
          const Icon(Icons.info_outline, color: Color(0xFF33A1FD), size: 14),
          const SizedBox(width: 8),
          Expanded(child: Text(
            'Trip starts at $_startLocation and ends at your chosen city.',
            style: const TextStyle(color: Color(0xFF8AABDD), fontSize: 11),
          )),
        ]),
      ),
      const SizedBox(height: 14),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 2.9,
        ),
        itemCount: filtered.length,
        itemBuilder: (_, i) {
          final loc = filtered[i];
          final sel = _endLocation == loc;
          return GestureDetector(
            onTap: () => setState(() => _endLocation = loc),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 170),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: sel ? const Color(0xFF40C9A2).withValues(alpha: 0.28) : const Color(0xFF141E2A),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: sel ? const Color(0xFF40C9A2) : const Color(0xFF2E3A50),
                  width: sel ? 2.0 : 1,
                ),
                boxShadow: sel ? [BoxShadow(color: const Color(0xFF40C9A2).withValues(alpha: 0.40), blurRadius: 14, spreadRadius: 1)] : [],
              ),
              child: Row(children: [
                Icon(
                  sel ? Icons.flag : Icons.flag_outlined,
                  color: sel ? const Color(0xFF40C9A2) : const Color(0xFF555566), size: 14,
                ),
                const SizedBox(width: 6),
                Expanded(child: Text(loc, overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: sel ? const Color(0xFFFDFFFC) : const Color(0xFFAAAAAA),
                      fontSize: 12, fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                    ))),
              ]),
            ),
          );
        },
      ),
      const SizedBox(height: 24),
    ]);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 9 — Interests
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _stepInterests() {
    // Groups: (label, emoji, color)
    // Covers all DB attraction subcategories: beach, waterfall, temple/mosque/church,
    // museum, wildlife, viewpoint, hiking, heritage, cultural, nature, landmark, art_gallery
    const group1 = [
      ('Beach',      '🏖️', Color(0xFF2176FF)),
      ('Waterfalls', '💧', Color(0xFF33A1FD)),
      ('Nature',     '🌿', Color(0xFF40C9A2)),
      ('Wildlife',   '🦅', Color(0xFF40C9A2)),
      ('Hiking',     '🥾', Color(0xFFFF8C42)),
      ('Viewpoints', '🏔️', Color(0xFF33A1FD)),
    ];
    const group2 = [
      ('Cultural',   '🏛️', Color(0xFFE040FB)),
      ('History',    '🗿', Color(0xFFE040FB)),
      ('Spiritual',  '🛕', Color(0xFFFFBE0B)),
      ('Museums',    '🏺', Color(0xFFE040FB)),
      ('Adventure',  '🧗', Color(0xFFFF8C42)),
      ('Food',       '🍜', Color(0xFFFFBE0B)),
      ('City',       '🌆', Color(0xFF888888)),
    ];

    Widget interestGrid(List<(String, String, Color)> opts) => GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 2.6,
      children: opts.map((o) {
        final sel = _interests.contains(o.$1);
        return GestureDetector(
          onTap: () => setState(() { sel ? _interests.remove(o.$1) : _interests.add(o.$1); }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 170),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: sel ? o.$3.withValues(alpha: 0.28) : const Color(0xFF141E2A),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: sel ? o.$3 : const Color(0xFF2E3A50), width: sel ? 2.0 : 1),
              boxShadow: sel ? [BoxShadow(color: o.$3.withValues(alpha: 0.45), blurRadius: 14, spreadRadius: 1)] : [],
            ),
            child: Row(children: [
              Text(o.$2, style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 7),
              Expanded(child: Text(o.$1, style: TextStyle(
                color: sel ? const Color(0xFFFDFFFC) : const Color(0xFF888888),
                fontSize: 12, fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
              ))),
              if (sel) Icon(Icons.check_circle_rounded, color: o.$3, size: 15),
            ]),
          ),
        );
      }).toList(),
    );

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFF141E2A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF2E3A50)),
        ),
        child: const Text(
          'Select all that apply',
          style: TextStyle(color: Color(0xFFDDDDDD), fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      const SizedBox(height: 10),
      _sectionLabel('🌍 Nature & Outdoors'),
      const SizedBox(height: 8),
      interestGrid(group1),
      const SizedBox(height: 14),
      _sectionLabel('🏛️ Culture & People'),
      const SizedBox(height: 8),
      interestGrid(group2),
      const SizedBox(height: 24),
    ]);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 10 — Travel Style
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _stepTravelStyle() {
    const opts = [
      ('relaxed', '😌', 'Relaxed',  'Slow pace — rest & recharge',     Color(0xFF40C9A2)),
      ('moderate','🚶', 'Moderate', 'Balanced mix of activities',       Color(0xFF2176FF)),
      ('fast',    '🏃', 'Active',   'Pack in as much as possible',      Color(0xFFFF8C42)),
    ];
    return Column(children: [
      ...opts.map((o) {
        final sel = _travelStyle == o.$1;
        return GestureDetector(
          onTap: () => setState(() => _travelStyle = o.$1),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: sel ? o.$5.withValues(alpha: 0.28) : const Color(0xFF141E2A),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: sel ? o.$5 : const Color(0xFF2E3A50), width: sel ? 2.0 : 1),
              boxShadow: sel ? [BoxShadow(color: o.$5.withValues(alpha: 0.45), blurRadius: 18, spreadRadius: 1)] : [],
            ),
            child: Row(children: [
              Container(
                width: 48, height: 48,
                decoration: BoxDecoration(color: o.$5.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(14)),
                child: Center(child: Text(o.$2, style: const TextStyle(fontSize: 24))),
              ),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(o.$3, style: TextStyle(
                  color: sel ? const Color(0xFFFDFFFC) : const Color(0xFFCCCCCC),
                  fontSize: 14, fontWeight: FontWeight.w700,
                )),
                const SizedBox(height: 3),
                Text(o.$4, style: TextStyle(
                  color: sel ? o.$5.withValues(alpha: 0.85) : const Color(0xFF555555),
                  fontSize: 12,
                )),
              ])),
              _radioCircle(sel, o.$5),
            ]),
          ),
        );
      }),
      const SizedBox(height: 12),
    ]);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 11 — Accommodation Types (visual, multi-select)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _stepAccommodation() {
    const opts = [
      ('Hotel',         '🏨', 'Comfortable rooms, good amenities',          Color(0xFF2176FF)),
      ('Guesthouse',    '🏡', 'Local family-run, authentic stay',           Color(0xFF40C9A2)),
      ('Resort',        '🏖️', 'Pool, beach access, full amenities',         Color(0xFFFFBE0B)),
      ('Eco Lodge',     '🌿', 'Nature immersed, sustainable travel',        Color(0xFF40C9A2)),
      ('Villa',         '🏠', 'Private, spacious, exclusive retreat',       Color(0xFFFFBE0B)),
      ('Hostel',        '🛏️', 'Social, budget-friendly, shared',            Color(0xFF33A1FD)),
      ('Boutique Hotel','🏰', 'Unique, design-led, intimate stays',         Color(0xFFE040FB)),
      ('Homestay',      '🏘️', 'Live with locals, cultural experience',      Color(0xFF40C9A2)),
      ('Cottage',       '🛖', 'Cozy, countryside feel',                     Color(0xFFFF8C42)),
      ('Bungalow',      '🏚️', 'Standalone house with private garden',       Color(0xFFFF8C42)),
      ('Camping',       '🏕️', 'Outdoor, adventure-style lodging',           Color(0xFF40C9A2)),
      ('Apartment',     '🏢', 'Self-catering, home-like comfort',           Color(0xFF888888)),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFF141E2A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF2E3A50)),
        ),
        child: const Text(
          'Select all types you\'d consider',
          style: TextStyle(color: Color(0xFFDDDDDD), fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      const SizedBox(height: 12),
      ...opts.map((o) {
        final sel = _accommodationTypes.contains(o.$1);
        return GestureDetector(
          onTap: () => setState(() { sel ? _accommodationTypes.remove(o.$1) : _accommodationTypes.add(o.$1); }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: sel ? o.$4.withValues(alpha: 0.28) : const Color(0xFF141E2A),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: sel ? o.$4 : const Color(0xFF2E3A50), width: sel ? 2.0 : 1),
              boxShadow: sel ? [BoxShadow(color: o.$4.withValues(alpha: 0.45), blurRadius: 16, spreadRadius: 1)] : [],
            ),
            child: Row(children: [
              Text(o.$2, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(o.$1, style: TextStyle(
                  color: sel ? const Color(0xFFFDFFFC) : const Color(0xFFCCCCCC),
                  fontSize: 13, fontWeight: FontWeight.w700,
                )),
                Text(o.$3, style: TextStyle(
                  color: sel ? o.$4.withValues(alpha: 0.85) : const Color(0xFF555555),
                  fontSize: 11,
                )),
              ])),
              _checkCircle(sel, o.$4),
            ]),
          ),
        );
      }),
      const SizedBox(height: 24),
    ]);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 12 — Transport (improved with contextual notes)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _stepTransport() {
    const opts = [
      ('Bus',     '🚌', 'Affordable & widely available',          null,                Color(0xFF33A1FD)),
      ('Train',   '🚂', 'Scenic routes across Sri Lanka',         'Nearby train stations will be suggested along your route.', Color(0xFF40C9A2)),
      ('Tuk-tuk', '🛺', 'Authentic local experience',             'PickMe & Uber Tuk options will be highlighted for easy booking.', Color(0xFFFFBE0B)),
      ('Vehicle', '🚗', 'Your own or rented vehicle',             'We\'ll estimate fuel costs and suggest stops.',               Color(0xFFFF8C42)),
      ('Ridehail','🚕', 'App-based taxi (PickMe / Uber)',         null,                Color(0xFFE040FB)),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFF141E2A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF2E3A50)),
        ),
        child: const Text(
          'Select all that apply',
          style: TextStyle(color: Color(0xFFDDDDDD), fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      const SizedBox(height: 12),
      ...opts.map((o) {
        final sel = _transportPrefs.contains(o.$1);
        return GestureDetector(
          onTap: () => setState(() { sel ? _transportPrefs.remove(o.$1) : _transportPrefs.add(o.$1); }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 170),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: sel ? o.$5.withValues(alpha: 0.28) : const Color(0xFF141E2A),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: sel ? o.$5 : const Color(0xFF2E3A50), width: sel ? 2.0 : 1),
              boxShadow: sel ? [BoxShadow(color: o.$5.withValues(alpha: 0.45), blurRadius: 14, spreadRadius: 1)] : [],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text(o.$2, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(o.$1, style: TextStyle(
                    color: sel ? const Color(0xFFFDFFFC) : const Color(0xFFCCCCCC),
                    fontSize: 13, fontWeight: FontWeight.w600,
                  )),
                  Text(o.$3, style: TextStyle(
                    color: sel ? o.$5.withValues(alpha: 0.85) : const Color(0xFF555555),
                    fontSize: 11,
                  )),
                ])),
                _checkCircle(sel, o.$5),
              ]),
              if (sel && o.$4 != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: o.$5.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: o.$5.withValues(alpha: 0.25)),
                  ),
                  child: Row(children: [
                    Icon(Icons.lightbulb_outline, color: o.$5, size: 12),
                    const SizedBox(width: 6),
                    Expanded(child: Text(o.$4!, style: TextStyle(
                      color: o.$5.withValues(alpha: 0.90), fontSize: 11,
                    ))),
                  ]),
                ),
              ],
            ]),
          ),
        );
      }),
      const SizedBox(height: 24),
    ]);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 13 — Vehicle Details (conditional)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _stepVehicleDetails() {
    const carsGroup = [
      ('Sedan',       '🚗',  'Classic 4-door comfort'),
      ('Hatchback',   '🚙',  'Compact & economical'),
      ('SUV',         '🛻',  'Great for rough roads'),
      ('Luxury Car',  '🏎️', 'Premium experience'),
      ('Pickup Truck','🛻',  'Rugged & versatile'),
    ];
    const vansGroup = [
      ('Mini Van',      '🚐',  'Ideal for small groups'),
      ('Van',           '🚌',  'Spacious group travel'),
      ('Camper Van',    '🏕️', 'Sleep & travel combined'),
      ('Private Coach', '🚍',  'Premium group rides'),
    ];
    const twoWheelGroup = [
      ('Scooter',    '🛵',  'Easy city rides'),
      ('Motorcycle', '🏍️', 'Flexible & scenic'),
      ('Bicycle',    '🚲',  'Eco-friendly'),
    ];
    const otherGroup = [
      ('Tuk-tuk', '🛺', 'Iconic Sri Lanka'),
    ];

    Widget vehicleTile(String name, String emoji, String desc) {
      final sel = _vehicleType == name;
      return GestureDetector(
        onTap: () => setState(() => _vehicleType = name),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 170),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: sel ? const Color(0xFFFF8C42).withValues(alpha: 0.28) : const Color(0xFF141E2A),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: sel ? const Color(0xFFFF8C42) : const Color(0xFF2E3A50),
              width: sel ? 2.0 : 1,
            ),
            boxShadow: sel ? [BoxShadow(color: const Color(0xFFFF8C42).withValues(alpha: 0.45), blurRadius: 14, spreadRadius: 1)] : [],
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(height: 4),
            Text(name, style: TextStyle(
              color: sel ? const Color(0xFFFF8C42) : const Color(0xFF999999),
              fontSize: 11, fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
            )),
            Text(desc, style: TextStyle(
              color: sel ? const Color(0xFFFF8C42).withValues(alpha: 0.70) : const Color(0xFF444455),
              fontSize: 9,
            )),
          ]),
        ),
      );
    }

    const fTypes = [
      ('Petrol',   '⛽', 'Widely available in Sri Lanka',       Color(0xFFFF8C42)),
      ('Diesel',   '🛢️', 'More efficient for long journeys',   Color(0xFF888888)),
      ('Hybrid',   '⚡', 'Fuel + charging — best of both',     Color(0xFF40C9A2)),
      ('Electric', '🔋', 'Charging stations will be suggested', Color(0xFF33A1FD)),
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Vehicle type — grouped by category
      _sectionLabel('Cars & Sedans'),
      Wrap(spacing: 8, runSpacing: 8,
          children: carsGroup.map((v) => vehicleTile(v.$1, v.$2, v.$3)).toList()),
      const SizedBox(height: 16),
      _sectionLabel('Vans & Coaches'),
      Wrap(spacing: 8, runSpacing: 8,
          children: vansGroup.map((v) => vehicleTile(v.$1, v.$2, v.$3)).toList()),
      const SizedBox(height: 16),
      _sectionLabel('Two-Wheelers'),
      Wrap(spacing: 8, runSpacing: 8,
          children: twoWheelGroup.map((v) => vehicleTile(v.$1, v.$2, v.$3)).toList()),
      const SizedBox(height: 16),
      _sectionLabel('Other'),
      Wrap(spacing: 8, runSpacing: 8,
          children: otherGroup.map((v) => vehicleTile(v.$1, v.$2, v.$3)).toList()),

      const SizedBox(height: 20),
      _sectionLabel('Fuel Type'),
      ...fTypes.map((f) {
        final sel = _fuelType == f.$1;
        return GestureDetector(
          onTap: () => setState(() => _fuelType = f.$1),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 170),
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: sel ? f.$4.withValues(alpha: 0.28) : const Color(0xFF141E2A),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: sel ? f.$4 : const Color(0xFF2E3A50), width: sel ? 2.0 : 1),
              boxShadow: sel ? [BoxShadow(color: f.$4.withValues(alpha: 0.45), blurRadius: 14, spreadRadius: 1)] : [],
            ),
            child: Row(children: [
              Text(f.$2, style: const TextStyle(fontSize: 22)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(f.$1, style: TextStyle(
                  color: sel ? const Color(0xFFFDFFFC) : const Color(0xFFCCCCCC),
                  fontSize: 13, fontWeight: FontWeight.w600,
                )),
                Text(f.$3, style: TextStyle(
                  color: sel ? f.$4.withValues(alpha: 0.85) : const Color(0xFF555555),
                  fontSize: 11,
                )),
              ])),
              _radioCircle(sel, f.$4),
            ]),
          ),
        );
      }),

      // EV/Hybrid note
      if (_fuelType == 'Electric' || _fuelType == 'Hybrid')
        Container(
          margin: const EdgeInsets.only(top: 4, bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF33A1FD).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF33A1FD).withValues(alpha: 0.28)),
          ),
          child: Row(children: [
            const Icon(Icons.ev_station_outlined, color: Color(0xFF33A1FD), size: 16),
            const SizedBox(width: 8),
            Expanded(child: Text(
              _fuelType == 'Electric'
                  ? 'Charging stations will be suggested along your route.'
                  : 'Both fuel stations and charging points will be highlighted.',
              style: const TextStyle(color: Color(0xFF8AABDD), fontSize: 11, height: 1.4),
            )),
          ]),
        ),

      const SizedBox(height: 24),
    ]);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 14 — Food Preferences (expanded)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _stepFood() {
    // Reusable chip builder for a group of options
    Widget chips(List<(String, String, Color)> opts) => Wrap(
      spacing: 8, runSpacing: 8,
      children: opts.map((o) {
        final sel = _foodPrefs.contains(o.$1);
        return GestureDetector(
          onTap: () => setState(() {
            sel ? _foodPrefs.remove(o.$1) : _foodPrefs.add(o.$1);
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 170),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: sel ? o.$3.withValues(alpha: 0.28) : const Color(0xFF141E2A),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: sel ? o.$3 : const Color(0xFF2E3A50),
                width: sel ? 2.0 : 1,
              ),
              boxShadow: sel ? [BoxShadow(color: o.$3.withValues(alpha: 0.45), blurRadius: 12, spreadRadius: 1)] : [],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(o.$2, style: const TextStyle(fontSize: 16)),
              const SizedBox(width: 6),
              Text(o.$1, style: TextStyle(
                color: sel ? o.$3 : const Color(0xFF888888),
                fontSize: 12,
                fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
              )),
            ]),
          ),
        );
      }).toList(),
    );

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFF141E2A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF2E3A50)),
        ),
        child: const Text(
          'Select everything that interests you',
          style: TextStyle(color: Color(0xFFDDDDDD), fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      const SizedBox(height: 10),
      // DB note — shows the user the data they'll benefit from
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1A0A),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFFFBE0B).withValues(alpha: 0.65)),
        ),
        child: Row(children: [
          const Icon(Icons.restaurant_outlined, color: Color(0xFFFFBE0B), size: 14),
          const SizedBox(width: 8),
          const Expanded(child: Text(
            'Over 1,200 restaurants, cafés, bakeries & bars across Sri Lanka are in our database — nearby options will appear on your Nearby screen.',
            style: TextStyle(color: Color(0xFFDDCC88), fontSize: 11, height: 1.4),
          )),
        ]),
      ),
      const SizedBox(height: 14),

      // ── Sri Lankan Cuisine ─────────────────────────────────────────────────
      _sectionLabel('🇱🇰 Sri Lankan Cuisine'),
      chips(const [
        ('Traditional Sri Lankan', '🍛', Color(0xFFFF8C42)),
        ('Local Cuisine',          '🫕', Color(0xFFFF8C42)),
        ('Street Food',            '🏪', Color(0xFFFFBE0B)),
      ]),

      const SizedBox(height: 16),

      // ── Dietary Preferences ────────────────────────────────────────────────
      _sectionLabel('🌿 Dietary'),
      chips(const [
        ('Vegan',        '🌱', Color(0xFF40C9A2)),
        ('Vegetarian',   '🥗', Color(0xFF40C9A2)),
        ('Halal',        '🕌', Color(0xFF40C9A2)),
        ('Healthy Meals','💪', Color(0xFF40C9A2)),
        ('Organic Food', '🌿', Color(0xFF40C9A2)),
      ]),

      const SizedBox(height: 16),

      // ── Dining Style ──────────────────────────────────────────────────────
      _sectionLabel('🍽️ Dining Style'),
      chips(const [
        ('Seafood',          '🦞', Color(0xFF33A1FD)),
        ('Fine Dining',      '🍽️', Color(0xFF33A1FD)),
        ('Cafés',            '☕', Color(0xFF888888)),
        ('Bakery',           '🥐', Color(0xFFFFBE0B)),
        ('Fast Food',        '🍔', Color(0xFFFFBE0B)),
        ('Bars & Drinks',    '🍺', Color(0xFF888888)),
        ('Buffet Dining',    '🍴', Color(0xFF33A1FD)),
        ('Luxury Dining',    '👑', Color(0xFFE040FB)),
      ]),

      const SizedBox(height: 16),

      // ── Flavors & Specialties ──────────────────────────────────────────────
      _sectionLabel('🌶️ Flavors & Specialties'),
      chips(const [
        ('Spicy Food',           '🌶️', Color(0xFFFF8C42)),
        ('BBQ & Grilled',        '🍖', Color(0xFFFF8C42)),
        ('Desserts & Sweets',    '🍰', Color(0xFFE040FB)),
        ('International Cuisine','🌍', Color(0xFF2176FF)),
        ('Fusion Cuisine',       '🍱', Color(0xFFE040FB)),
      ]),

      const SizedBox(height: 16),

      // ── Setting & Ambiance ─────────────────────────────────────────────────
      _sectionLabel('🌊 Setting & Ambiance'),
      chips(const [
        ('Beachside Dining',       '🏖️', Color(0xFF33A1FD)),
        ('Mountain View Dining',   '🏔️', Color(0xFF40C9A2)),
        ('Night Food Spots',       '🌙', Color(0xFF2176FF)),
        ('Romantic Dining',        '🕯️', Color(0xFFE040FB)),
        ('Family-Friendly Dining', '👨‍👩‍👧', Color(0xFFFFBE0B)),
        ('Adventure Food',         '🎒', Color(0xFFFF8C42)),
      ]),

      const SizedBox(height: 24),
    ]);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // STEP 15 — Place Type (multi-select: hidden gems AND/OR popular)
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _stepPlaceType() {
    // Attraction subcategory chips — map directly to DB `subcategory` values
    // (711 attractions + 554 parks collected across Sri Lanka)
    const attractionTypes = [
      ('Beaches',          '🏖️', 'beach',      Color(0xFF2176FF)),
      ('Waterfalls',       '💧', 'waterfall',  Color(0xFF33A1FD)),
      ('Temples & Shrines','🛕', 'temple',     Color(0xFFFFBE0B)),
      ('Wildlife & Safari','🐘', 'wildlife',   Color(0xFF40C9A2)),
      ('Viewpoints',       '🏔️', 'viewpoint',  Color(0xFF33A1FD)),
      ('Hiking Trails',    '🥾', 'hiking',     Color(0xFFFF8C42)),
      ('Heritage & Ruins', '🏛️', 'heritage',   Color(0xFFE040FB)),
      ('Museums',          '🏺', 'museum',     Color(0xFFE040FB)),
      ('Nature & Gardens', '🌿', 'nature',     Color(0xFF40C9A2)),
      ('Hidden Gems',      '💎', 'hidden_gem', Color(0xFFE040FB)),
      ('Landmarks',        '📍', 'landmark',   Color(0xFF888888)),
      ('Art & Galleries',  '🎨', 'art_gallery',Color(0xFFE040FB)),
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFF141E2A),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF2E3A50)),
        ),
        child: const Text(
          'Choose the attraction types you\'d like in your itinerary. Select all that apply.',
          style: TextStyle(color: Color(0xFFDDDDDD), fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      const SizedBox(height: 10),
      // DB context note
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: const Color(0xFF0D1829),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.65)),
        ),
        child: Row(children: [
          const Icon(Icons.place_outlined, color: Color(0xFF33A1FD), size: 14),
          const SizedBox(width: 8),
          const Expanded(child: Text(
            '711 attractions & 554 parks collected across Sri Lanka — your picks will appear on your Nearby screen too.',
            style: TextStyle(color: Color(0xFFAABBDD), fontSize: 11, height: 1.4),
          )),
        ]),
      ),
      const SizedBox(height: 16),
      Wrap(
        spacing: 9, runSpacing: 9,
        children: attractionTypes.map((o) {
          final sel = _placeTypes.contains(o.$3);
          return GestureDetector(
            onTap: () => setState(() {
              sel ? _placeTypes.remove(o.$3) : _placeTypes.add(o.$3);
            }),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 170),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: sel ? o.$4.withValues(alpha: 0.28) : const Color(0xFF141E2A),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: sel ? o.$4 : const Color(0xFF2E3A50),
                  width: sel ? 2.0 : 1,
                ),
                boxShadow: sel
                    ? [BoxShadow(color: o.$4.withValues(alpha: 0.45), blurRadius: 12, spreadRadius: 1)]
                    : [],
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(o.$2, style: const TextStyle(fontSize: 16)),
                const SizedBox(width: 7),
                Text(o.$1, style: TextStyle(
                  color: sel ? const Color(0xFFFDFFFC) : const Color(0xFF888888),
                  fontSize: 12, fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                )),
                if (sel) ...[
                  const SizedBox(width: 5),
                  Icon(Icons.check_circle_rounded, color: o.$4, size: 14),
                ],
              ]),
            ),
          );
        }).toList(),
      ),
      if (_placeTypes.length >= 3) ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF40C9A2).withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF40C9A2).withValues(alpha: 0.28)),
          ),
          child: Row(children: [
            const Icon(Icons.auto_awesome, color: Color(0xFF40C9A2), size: 14),
            const SizedBox(width: 8),
            Expanded(child: Text(
              '${_placeTypes.length} attraction types selected — your itinerary will be rich and varied.',
              style: const TextStyle(color: Color(0xFF40C9A2), fontSize: 11, height: 1.4),
            )),
          ]),
        ),
      ],
      const SizedBox(height: 24),
    ]);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // NEXT BUTTON
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildNextBtn() {
    final isLast = _currentVisibleIndex == _totalVisibleSteps - 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      child: GestureDetector(
        onTap: _goNext,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: double.infinity,
          height: 54,
          decoration: BoxDecoration(
            gradient: _canGoNext
                ? LinearGradient(
                    colors: isLast
                        ? [const Color(0xFF40C9A2), const Color(0xFF6FDDB8)]
                        : [const Color(0xFFD98B5A), const Color(0xFFEAA070)],
                    begin: Alignment.centerLeft, end: Alignment.centerRight,
                  )
                : const LinearGradient(colors: [
                    Color(0xFFD98B5A),
                    Color(0xFFEAA070),
                  ]),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.35),
              width: 1.5,
            ),
            boxShadow: _canGoNext ? [BoxShadow(
              color: (isLast ? const Color(0xFF40C9A2) : const Color(0xFFD98B5A)).withValues(alpha: 0.38),
              blurRadius: 16, offset: const Offset(0, 6),
            )] : [],
          ),
          child: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(
              isLast ? Icons.auto_awesome : Icons.arrow_forward_rounded,
              color: _canGoNext ? Colors.white : Colors.white38, size: 18,
            ),
            const SizedBox(width: 10),
            Text(
              isLast ? 'Generate My Itinerary' : 'Continue',
              style: TextStyle(
                color: _canGoNext ? Colors.white : Colors.white38,
                fontSize: 15, fontWeight: FontWeight.w700,
              ),
            ),
          ])),
        ),
      ),
    );
  }

  Widget _buildSkipBtn() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
      child: GestureDetector(
        onTap: _skipStep,
        child: Container(
          width: double.infinity,
          height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFF1E2535),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF4A5570), width: 1.2),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.skip_next_outlined, color: Color(0xFFBBBBCC), size: 16),
              SizedBox(width: 6),
              Text(
                'Skip',
                style: TextStyle(
                  color: Color(0xFFBBBBCC),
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

  Widget _buildBackBtn() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: GestureDetector(
        onTap: _goPrev,
        child: Container(
          width: double.infinity,
          height: 46,
          decoration: BoxDecoration(
            color: const Color(0xFF141115),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFF2A2A3A),
              width: 1,
            ),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.arrow_back, color: Color(0xFFBBBBCC), size: 16),
              SizedBox(width: 8),
              Text(
                'Back',
                style: TextStyle(
                  color: Color(0xFFBBBBCC),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // GENERATING SCREEN
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _buildGeneratingScreen() {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1320),
      body: Stack(children: [
        _buildBg(),
        SafeArea(child: Center(child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (_generationError == null) ...[
              ScaleTransition(
                scale: _pulseAnim,
                child: Container(
                  width: 100, height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(colors: [Color(0xFF2176FF), Color(0xFF33A1FD)]),
                    boxShadow: [BoxShadow(
                      color: const Color(0xFF2176FF).withValues(alpha: 0.50),
                      blurRadius: 40, spreadRadius: 4,
                    )],
                  ),
                  child: const Icon(Icons.auto_awesome, color: Colors.white, size: 44),
                ),
              ),
              const SizedBox(height: 32),
              const Text('Creating Your Perfect\nSri Lanka Trip',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFFFDFFFC), fontSize: 24,
                    fontWeight: FontWeight.w800, height: 1.3,
                  )),
              const SizedBox(height: 12),
              const Text(
                'Optimizing your itinerary using our\nAI-powered planning engine...',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFFCCCCCC), fontSize: 14, height: 1.5),
              ),
              const SizedBox(height: 36),
              _buildDots(),
              const SizedBox(height: 36),
            ],
            Wrap(
              spacing: 8, runSpacing: 8, alignment: WrapAlignment.center,
              children: [
                _chip('$_days days',            Icons.calendar_today_outlined),
                _chip('LKR ${_fmtBudget(_budgetLkr)}', Icons.account_balance_wallet_outlined),
                _chip(_startLocation,           Icons.location_on_outlined),
                _chip(_derivedAccommodation,    Icons.hotel_outlined),
                if (_interests.isNotEmpty)
                  _chip('${_interests.length} interests', Icons.favorite_outline),
              ],
            ),
            if (_generationError != null) ...[
              const SizedBox(height: 28),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.redAccent.withValues(alpha: 0.45)),
                ),
                child: Column(children: [
                  const Icon(Icons.error_outline, color: Colors.redAccent, size: 28),
                  const SizedBox(height: 10),
                  Text(_generationError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.redAccent, fontSize: 13, height: 1.4)),
                  const SizedBox(height: 16),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    GestureDetector(
                      onTap: () => setState(() { _isGenerating = false; _generationError = null; }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A2035),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF2A3350)),
                        ),
                        child: const Text('Go Back',
                            style: TextStyle(color: Color(0xFF888888), fontSize: 13, fontWeight: FontWeight.w600)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: _generateAndLaunch,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFF2176FF), Color(0xFF33A1FD)]),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text('Try Again',
                            style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ]),
                ]),
              ),
            ],
          ]),
        ))),
      ]),
    );
  }

  Widget _buildDots() {
    return AnimatedBuilder(
      animation: _loadingCtrl,
      builder: (_, child) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(3, (i) {
            final phase = (_loadingCtrl.value + i / 3) % 1.0;
            final scale = phase < 0.5 ? 0.6 + 0.4 * (phase * 2) : 0.6 + 0.4 * ((1 - phase) * 2);
            final size  = 10.0 * scale;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: size, height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF33A1FD).withValues(alpha: 0.85),
              ),
            );
          }),
        );
      },
    );
  }

  Widget _chip(String label, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF0D1829),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.70)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: const Color(0xFF33A1FD), size: 12),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(
            color: Color(0xFFAAD4FF), fontSize: 11, fontWeight: FontWeight.w600)),
      ]),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // SHARED HELPERS
  // ═══════════════════════════════════════════════════════════════════════════

  Widget _largeTile({
    required String emoji,
    required String title,
    required String subtitle,
    required bool selected,
    required Color accentColor,
    required List<Color> bgGradient,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: selected ? LinearGradient(colors: bgGradient, begin: Alignment.topLeft, end: Alignment.bottomRight) : null,
          color: selected ? null : const Color(0xFF1A2035),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? accentColor : const Color(0xFF252D40), width: selected ? 1.5 : 1),
          boxShadow: selected ? [BoxShadow(color: accentColor.withValues(alpha: 0.22), blurRadius: 18, offset: const Offset(0, 5))] : [],
        ),
        child: Row(children: [
          Text(emoji, style: const TextStyle(fontSize: 34)),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(
              color: selected ? const Color(0xFFFDFFFC) : const Color(0xFFCCCCCC),
              fontSize: 16, fontWeight: FontWeight.w700,
            )),
            const SizedBox(height: 4),
            Text(subtitle, style: TextStyle(
              color: selected ? const Color(0xFFCCCCCC).withValues(alpha: 0.75) : const Color(0xFF555555),
              fontSize: 12,
            )),
          ])),
          _radioCircle(selected, accentColor),
        ]),
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(label,
          style: const TextStyle(
              color: Color(0xFF000000), fontSize: 12,
              fontWeight: FontWeight.w700, letterSpacing: 0.6)),
    );
  }

  Widget _radioCircle(bool selected, Color color) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 22, height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? color : Colors.transparent,
        border: Border.all(color: selected ? color : const Color(0xFF444455), width: 1.5),
      ),
      child: selected ? const Icon(Icons.check_rounded, color: Colors.white, size: 12) : null,
    );
  }

  Widget _checkCircle(bool selected, Color color) => _radioCircle(selected, color);

  Widget _circleBtn(IconData icon, VoidCallback? onTap) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52, height: 52,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: enabled
              ? const Color(0xFF2176FF).withValues(alpha: 0.14)
              : const Color(0xFF252D40).withValues(alpha: 0.50),
          border: Border.all(
            color: enabled ? const Color(0xFF2176FF).withValues(alpha: 0.50) : const Color(0xFF353545),
          ),
        ),
        child: Icon(icon,
            color: enabled ? const Color(0xFF33A1FD) : const Color(0xFF444455), size: 22),
      ),
    );
  }
}
