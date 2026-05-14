import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import 'dayout_screen.dart';

// ─── Step IDs ─────────────────────────────────────────────────────────────────
const int _sGroupType      = 0;
const int _sGroupSize      = 1;
const int _sHasDestination = 2;
const int _sDestination    = 3;
const int _sInterests      = 4;
const int _sStartLocation  = 5;
const int _sDuration       = 6;
const int _sBudget         = 7;
const int _sTransport      = 8;

// ─── Budget helpers ────────────────────────────────────────────────────────────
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

String _formatBudget(double v) {
  final intPart = v.truncate();
  return intPart == 0 ? '0' : _insertCommas(intPart.toString());
}

class _CurrencyFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final text = newValue.text;
    final cursorPos = newValue.selection.baseOffset.clamp(0, text.length);
    String intDigits = '';
    bool hasDecimal = false;
    for (int i = 0; i < text.length; i++) {
      final ch = text[i];
      final code = ch.codeUnitAt(0);
      if (code >= 48 && code <= 57) {
        if (!hasDecimal) intDigits += ch;
      } else if (ch == '.' && !hasDecimal) {
        hasDecimal = true;
      }
    }
    if (intDigits.isEmpty) {
      return newValue.copyWith(
          text: '', selection: const TextSelection.collapsed(offset: 0));
    }
    intDigits = intDigits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    final formatted = intDigits.isEmpty ? '0' : _insertCommas(intDigits);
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

// ─── Screen ────────────────────────────────────────────────────────────────────
class DayOutOnboardingScreen extends StatefulWidget {
  const DayOutOnboardingScreen({super.key});

  @override
  State<DayOutOnboardingScreen> createState() => _DayOutOnboardingScreenState();
}

class _DayOutOnboardingScreenState extends State<DayOutOnboardingScreen>
    with TickerProviderStateMixin {

  // ── Step nav ──────────────────────────────────────────────────────────────
  int  _currentStep  = _sGroupType;
  bool _goingForward = true;

  // ── Inputs ────────────────────────────────────────────────────────────────
  String            _groupType       = '';
  int               _groupSize       = 2;
  bool?             _hasDestination;
  String            _destination     = '';
  final Set<String> _interests       = {};
  String            _startLocation   = '';
  bool              _usingGpsLoc     = false;
  String            _duration        = '';
  double            _budgetPerPerson = 0;
  final Set<String> _transports      = {};

  // ── UI state ──────────────────────────────────────────────────────────────
  bool    _isGenerating  = false;
  String? _generationError;
  String  _userName      = 'there';
  bool    _fetchingGps   = false;

  // ── Controllers ───────────────────────────────────────────────────────────
  late final TextEditingController _budgetCtrl;
  late final TextEditingController _destinationCtrl;
  late AnimationController         _loadingCtrl;
  late Animation<double>           _pulseAnim;

  // ── Design tokens ─────────────────────────────────────────────────────────
  static const _bg        = Color(0xFF0E1321);
  static const _surface   = Color(0xFF151D2E);
  static const _elevated  = Color(0xFF1C2537);
  static const _border    = Color(0xFF252E45);
  static const _amber     = Color(0xFFFF8C42);
  static const _teal      = Color(0xFF40C9A2);
  static const _textPri   = Color(0xFFF8FAFC);
  static const _textSec   = Color(0xFF94A3B8);
  static const _textMuted = Color(0xFF475569);

  // ── Data ──────────────────────────────────────────────────────────────────
  static const _locations = [
    'Colombo', 'Kandy', 'Galle', 'Negombo', 'Jaffna', 'Anuradhapura',
    'Polonnaruwa', 'Sigiriya', 'Trincomalee', 'Batticaloa', 'Nuwara Eliya',
    'Ella', 'Mirissa', 'Unawatuna', 'Dambulla', 'Matara', 'Arugam Bay',
    'Hikkaduwa', 'Hambantota', 'Yala', 'Udawalawe', 'Haputale',
  ];

  static const _popularDests = [
    'Colombo', 'Kandy', 'Galle', 'Ella', 'Sigiriya', 'Mirissa',
    'Nuwara Eliya', 'Anuradhapura', 'Arugam Bay', 'Hikkaduwa', 'Yala',
    'Unawatuna', 'Trincomalee', 'Dambulla', 'Pinnawala', 'Horton Plains',
  ];

  static const _interestOptions = [
    ('Nature',       '🌿'), ('Beach',       '🏖️'),
    ('Culture',      '🏛️'), ('Wildlife',    '🦁'),
    ('Adventure',    '🧗'), ('Food & Dining','🍜'),
    ('Historical',   '🏰'), ('Relaxation',  '🧘'),
    ('Shopping',     '🛍️'), ('Tea Country', '🍵'),
    ('Waterfalls',   '💧'), ('Surfing',     '🏄'),
  ];

  static const _transportOptions = [
    ('own_vehicle', Icons.directions_car_outlined,  'Own Vehicle',    'Great for flexible routes'),
    ('public_bus',  Icons.directions_bus_outlined,  'Public Bus',     'Budget-friendly & scenic'),
    ('train',       Icons.train_outlined,           'Train',          'Comfortable & panoramic'),
    ('tuk_tuk',     Icons.electric_rickshaw,        'Tuk-tuk',        'Authentic local experience'),
    ('walking',     Icons.directions_walk_outlined, 'Walking',        'For short distances'),
    ('flexible',    Icons.swap_horiz,               'Any / Flexible', 'Open to whatever works'),
  ];

  // ── Lifecycle ─────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _budgetCtrl      = TextEditingController();
    _destinationCtrl = TextEditingController();
    _loadingCtrl     = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _pulseAnim = Tween<double>(begin: 0.88, end: 1.12).animate(
      CurvedAnimation(parent: _loadingCtrl, curve: Curves.easeInOut),
    );
    _loadUserName();
  }

  Future<void> _loadUserName() async {
    final name = await AuthService.getUserName();
    if (mounted) setState(() => _userName = name.split(' ').first);
  }

  @override
  void dispose() {
    _budgetCtrl.dispose();
    _destinationCtrl.dispose();
    _loadingCtrl.dispose();
    super.dispose();
  }

  // ── Visible steps ─────────────────────────────────────────────────────────
  List<int> get _visibleSteps {
    final s = <int>[_sGroupType];
    if (_groupType != 'Solo' && _groupType != 'Couple') s.add(_sGroupSize);
    s.add(_sHasDestination);
    if (_hasDestination == true)  s.add(_sDestination);
    if (_hasDestination == false) s.add(_sInterests);
    s.addAll([_sStartLocation, _sDuration, _sBudget, _sTransport]);
    return s;
  }

  int get _currentVisibleIndex => _visibleSteps.indexOf(_currentStep);
  int get _totalVisibleSteps   => _visibleSteps.length;

  // ── Validation ────────────────────────────────────────────────────────────
  bool get _canGoNext {
    switch (_currentStep) {
      case _sGroupType:      return _groupType.isNotEmpty;
      case _sGroupSize:      return _groupSize >= 1;
      case _sHasDestination: return _hasDestination != null;
      case _sDestination:    return _destination.trim().isNotEmpty;
      case _sInterests:      return _interests.isNotEmpty;
      case _sStartLocation:  return _startLocation.isNotEmpty;
      case _sDuration:       return _duration.isNotEmpty;
      case _sBudget:         return _budgetPerPerson > 0;
      case _sTransport:      return _transports.isNotEmpty;
      default:               return true;
    }
  }

  String get _validationMsg {
    switch (_currentStep) {
      case _sGroupType:      return 'Please select who is joining you.';
      case _sHasDestination: return 'Please let us know if you have a place in mind.';
      case _sDestination:    return 'Please enter or select a destination.';
      case _sInterests:      return 'Select at least one interest.';
      case _sStartLocation:  return 'Please select your starting location.';
      case _sDuration:       return 'Please select half day or full day.';
      case _sBudget:         return 'Please enter a budget per person greater than zero.';
      case _sTransport:      return 'Please select at least one transport option.';
      default:               return 'Please complete this step.';
    }
  }

  // ── Navigation ────────────────────────────────────────────────────────────
  void _goNext() {
    _flushControllers();
    if (!_canGoNext) { _showHint(_validationMsg); return; }
    final idx = _currentVisibleIndex;
    if (idx == _totalVisibleSteps - 1) { _generateAndLaunch(); return; }
    setState(() { _goingForward = true; _currentStep = _visibleSteps[idx + 1]; });
  }

  void _goPrev() {
    final idx = _currentVisibleIndex;
    if (idx == 0) { Navigator.pop(context); return; }
    setState(() { _goingForward = false; _currentStep = _visibleSteps[idx - 1]; });
  }

  static const _kSkippableSteps = {_sInterests};

  bool get _canSkip => _kSkippableSteps.contains(_currentStep);

  void _skipStep() {
    final idx = _currentVisibleIndex;
    if (idx == _totalVisibleSteps - 1) { _generateAndLaunch(); return; }
    setState(() { _goingForward = true; _currentStep = _visibleSteps[idx + 1]; });
  }

  void _flushControllers() {
    final b = _budgetCtrl.text.replaceAll(',', '').trim();
    if (b.isNotEmpty) {
      final v = double.tryParse(b) ?? _budgetPerPerson;
      _budgetPerPerson = v.clamp(0, 99000000);
      _budgetCtrl.text = _formatBudget(_budgetPerPerson);
    }
    final d = _destinationCtrl.text.trim();
    if (d.isNotEmpty) _destination = d;
  }

  void _showHint(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: const Color(0xFF1C2537),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      duration: const Duration(seconds: 2),
    ));
  }

  // ── GPS location ──────────────────────────────────────────────────────────
  Future<void> _useCurrentLocation() async {
    setState(() => _fetchingGps = true);
    final loc = await LocationService.instance.getCurrentLocation();
    if (!mounted) return;
    if (loc.hasLocation) {
      final place = loc.nearestPlace;
      if (place != null) {
        setState(() {
          _startLocation = place;
          _usingGpsLoc   = true;
          _fetchingGps   = false;
        });
      } else {
        final lat = loc.position!.latitude.toStringAsFixed(3);
        final lng = loc.position!.longitude.toStringAsFixed(3);
        setState(() {
          _startLocation = '$lat°N, $lng°E';
          _usingGpsLoc   = true;
          _fetchingGps   = false;
        });
      }
    } else {
      setState(() { _fetchingGps = false; _usingGpsLoc = false; });
      _showHint(loc.error ?? 'Could not detect location. Please select manually.');
    }
  }

  // ── Transport toggle (flexible is mutually exclusive) ─────────────────────
  void _toggleTransport(String value) {
    setState(() {
      if (value == 'flexible') {
        _transports.clear();
        _transports.add('flexible');
      } else {
        _transports.remove('flexible');
        if (_transports.contains(value)) {
          _transports.remove(value);
        } else {
          _transports.add(value);
        }
      }
    });
  }

  // ── Plan generation ───────────────────────────────────────────────────────
  Future<void> _generateAndLaunch() async {
    _flushControllers();
    setState(() { _isGenerating = true; _generationError = null; });

    final profileDict = {
      'has_destination':       _hasDestination,
      'destination':           _hasDestination == true ? _destination : null,
      'interests':             _interests.toList(),
      'start_location':        _startLocation,
      'group_size':            _groupType == 'Solo' ? 1
                                 : (_groupType == 'Couple' ? 2 : _groupSize),
      'has_kids':              _groupType == 'Family',
      'duration':              _duration,
      'budget_per_person_lkr': _budgetPerPerson,
      'transport_preference':  _transports.join(', '),
    };

    try {
      final planData = await ApiService.generateDayoutPlan(profileDict);
      if (!mounted) return;

      final dest = planData['destination'] as String? ?? _destination;
      final welcome =
          "Great news, $_userName! Here's your personalised day out "
          "${dest.isNotEmpty ? 'to $dest' : 'plan'}. "
          "Feel free to ask me to change the destination, duration, budget, activities, or transport.";

      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 500),
          pageBuilder: (context, animation, secondaryAnimation) => DayOutScreen(
            initialPlan:           planData,
            initialProfile:        profileDict,
            initialWelcomeMessage: welcome,
          ),
          transitionsBuilder: (context, animation, secondaryAnimation, child) =>
              FadeTransition(
                opacity: CurvedAnimation(parent: animation, curve: Curves.easeIn),
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.04),
                    end: Offset.zero,
                  ).animate(CurvedAnimation(
                      parent: animation, curve: Curves.easeOut)),
                  child: child,
                ),
              ),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _generationError = e.message);
    } catch (_) {
      if (mounted) {
        setState(() =>
            _generationError = 'Connection error. Please check your network.');
      }
    }
  }

  // ── Step copy ─────────────────────────────────────────────────────────────
  String get _stepTitle {
    switch (_currentStep) {
      case _sGroupType:      return "Who's joining the adventure?";
      case _sGroupSize:      return "How many people?";
      case _sHasDestination: return "Do you have a place in mind?";
      case _sDestination:    return "Where do you want to go?";
      case _sInterests:      return "What are you in the mood for?";
      case _sStartLocation:  return "Where are you starting from?";
      case _sDuration:       return "How long is your day out?";
      case _sBudget:         return "Budget per person?";
      case _sTransport:      return "How will you get around?";
      default:               return '';
    }
  }

  String get _stepSubtitle {
    switch (_currentStep) {
      case _sGroupType:      return "Let's plan the perfect Sri Lanka day out";
      case _sGroupSize:      return "We'll adjust the plan for your group size";
      case _sHasDestination: return "Tell us what kind of day you're after";
      case _sDestination:    return "Pick a destination and we'll handle the rest";
      case _sInterests:      return "We'll find the perfect spot that matches you";
      case _sStartLocation:  return "We'll plan the best route from there";
      case _sDuration:       return "Half a day of fun or the full experience?";
      case _sBudget:         return "We'll personalise activities to fit your budget";
      case _sTransport:      return "Select all options you're happy to use";
      default:               return '';
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_isGenerating) return _buildGeneratingScreen();
    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          _buildBg(),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTopBar(),
                _buildProgressBar(),
                _buildStepHeader(),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 280),
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: Offset(_goingForward ? 0.18 : -0.18, 0),
                          end: Offset.zero,
                        ).animate(CurvedAnimation(
                            parent: anim, curve: Curves.easeOutCubic)),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey(_currentStep),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                        child: _buildStepContent(_currentStep),
                      ),
                    ),
                  ),
                ),
                if (_canSkip) _buildSkipBtn(),
                _buildBottomBar(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Background ────────────────────────────────────────────────────────────
  Widget _buildBg() {
    return Stack(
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
  }

  // ── Top bar ───────────────────────────────────────────────────────────────
  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: _goPrev,
            child: Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _elevated,
                border: Border.all(color: _border),
              ),
              child: const Icon(Icons.arrow_back_ios_new,
                  color: _textSec, size: 15),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Row(
              children: const [
                Text('☀️', style: TextStyle(fontSize: 16)),
                SizedBox(width: 8),
                Text(
                  'Day Out Planner',
                  style: TextStyle(
                    color: _textPri,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: _elevated,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _border),
            ),
            child: Text(
              '${_currentVisibleIndex + 1} of $_totalVisibleSteps',
              style: const TextStyle(
                  color: _textSec, fontSize: 12, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  // ── Progress bar ──────────────────────────────────────────────────────────
  Widget _buildProgressBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Row(
        children: List.generate(_totalVisibleSteps, (i) {
          final completed = i < _currentVisibleIndex;
          final current   = i == _currentVisibleIndex;
          return Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              height: 3,
              margin: EdgeInsets.only(
                  right: i < _totalVisibleSteps - 1 ? 4 : 0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: completed ? _teal : current ? _amber : _border,
              ),
            ),
          );
        }),
      ),
    );
  }

  // ── Step header ───────────────────────────────────────────────────────────
  Widget _buildStepHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Text(
              _stepTitle,
              key: ValueKey('t$_currentStep'),
              style: const TextStyle(
                color: _textPri,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.2,
              ),
            ),
          ),
          const SizedBox(height: 4),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Text(
              _stepSubtitle,
              key: ValueKey('s$_currentStep'),
              style: const TextStyle(
                  color: Color(0xFFFFFFFF), fontSize: 13, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  // ── Skip button ───────────────────────────────────────────────────────────
  Widget _buildSkipBtn() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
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

  // ── Bottom bar ────────────────────────────────────────────────────────────
  Widget _buildBottomBar() {
    final isLast = _currentVisibleIndex == _totalVisibleSteps - 1;
    return Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
          decoration: const BoxDecoration(
            color: _bg,
            border: Border(top: BorderSide(color: _border)),
          ),
          child: Row(
            children: [
              GestureDetector(
                onTap: _goPrev,
                child: Container(
                  width: 52, height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _elevated,
                    border: Border.all(color: _border),
                  ),
                  child: const Icon(Icons.arrow_back_ios_new,
                      color: _textSec, size: 17),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: _goNext,
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [_amber, Color(0xFFFFAA5A)],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.35),
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: _amber.withValues(alpha: 0.28),
                          blurRadius: 16,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        isLast ? 'Generate My Day Plan ☀️' : 'Continue →',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
  }

  // ── Step router ───────────────────────────────────────────────────────────
  Widget _buildStepContent(int step) {
    switch (step) {
      case _sGroupType:      return _buildGroupTypeStep();
      case _sGroupSize:      return _buildGroupSizeStep();
      case _sHasDestination: return _buildHasDestinationStep();
      case _sDestination:    return _buildDestinationStep();
      case _sInterests:      return _buildInterestsStep();
      case _sStartLocation:  return _buildStartLocationStep();
      case _sDuration:       return _buildDurationStep();
      case _sBudget:         return _buildBudgetStep();
      case _sTransport:      return _buildTransportStep();
      default:               return const SizedBox.shrink();
    }
  }

  // ── Step: Group Type — 2×2 grid ───────────────────────────────────────────
  Widget _buildGroupTypeStep() {
    final options = [
      ('Solo',    Icons.person_outline,  'Just you'),
      ('Couple',  Icons.favorite_outline,'Two of you'),
      ('Friends', Icons.group_outlined,  'A group of friends'),
      ('Family',  Icons.family_restroom, 'Family with kids'),
    ];

    return Column(
      children: [
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.55,
          children: options.map((opt) {
            final sel = _groupType == opt.$1;
            return GestureDetector(
              onTap: () => setState(() {
                _groupType = opt.$1;
                if (opt.$1 == 'Solo')   _groupSize = 1;
                if (opt.$1 == 'Couple') _groupSize = 2;
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  color: sel ? _amber.withValues(alpha: 0.28) : _surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: sel ? _amber : _border,
                    width: sel ? 2.0 : 1,
                  ),
                  boxShadow: sel
                      ? [BoxShadow(
                          color: _amber.withValues(alpha: 0.45),
                          blurRadius: 16,
                          spreadRadius: 1,
                          offset: const Offset(0, 2),
                        )]
                      : null,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: sel
                            ? _amber.withValues(alpha: 0.18)
                            : _elevated,
                      ),
                      child: Icon(opt.$2,
                          color: sel ? _amber : _textSec, size: 22),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      opt.$1,
                      style: TextStyle(
                        color: sel ? _textPri : _textSec,
                        fontSize: 14,
                        fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      opt.$3,
                      style: TextStyle(
                        color: sel
                            ? _amber.withValues(alpha: 0.75)
                            : _textMuted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  // ── Step: Group Size ──────────────────────────────────────────────────────
  Widget _buildGroupSizeStep() {
    return Column(
      children: [
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _counterBtn(Icons.remove, () {
                if (_groupSize > 2) setState(() => _groupSize--);
              }),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 36),
                child: Column(
                  children: [
                    Text(
                      '$_groupSize',
                      style: const TextStyle(
                        color: _textPri,
                        fontSize: 56,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text('people',
                        style: TextStyle(color: _textSec, fontSize: 14)),
                  ],
                ),
              ),
              _counterBtn(Icons.add, () {
                if (_groupSize < 30) setState(() => _groupSize++);
              }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _counterBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48, height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: _elevated,
          border: Border.all(color: _border),
        ),
        child: Icon(icon, color: _textSec, size: 22),
      ),
    );
  }

  // ── Step: Has Destination ─────────────────────────────────────────────────
  Widget _buildHasDestinationStep() {
    final options = [
      ('yes', Icons.place_outlined,   "Yes, I have a place in mind",
          "Tell us where and we'll plan your day"),
      ('no',  Icons.explore_outlined, "Surprise me!",
          "We'll suggest the perfect destination for you"),
    ];
    final current = _hasDestination == null
        ? ''
        : (_hasDestination! ? 'yes' : 'no');

    return Column(
      children: [
        const SizedBox(height: 16),
        ...options.map((opt) {
          final sel = current == opt.$1;
          return GestureDetector(
            onTap: () => setState(() {
              _hasDestination = opt.$1 == 'yes';
              if (opt.$1 == 'no') _destination = '';
            }),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: sel ? _amber.withValues(alpha: 0.28) : _surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: sel ? _amber : _border, width: sel ? 2.0 : 1),
                boxShadow: sel
                    ? [BoxShadow(
                        color: _amber.withValues(alpha: 0.45),
                        blurRadius: 16,
                        spreadRadius: 1,
                        offset: const Offset(0, 2),
                      )]
                    : null,
              ),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 48, height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: sel
                          ? _amber.withValues(alpha: 0.18)
                          : _elevated,
                    ),
                    child: Icon(opt.$2,
                        color: sel ? _amber : _textSec, size: 24),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          opt.$3,
                          style: TextStyle(
                            color: sel ? _textPri : _textSec,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(opt.$4,
                            style: const TextStyle(
                                color: _textMuted, fontSize: 12)),
                      ],
                    ),
                  ),
                  if (sel)
                    const Icon(Icons.check_circle_rounded,
                        color: _amber, size: 22),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  // ── Step: Destination ─────────────────────────────────────────────────────
  Widget _buildDestinationStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _border),
          ),
          child: TextField(
            controller: _destinationCtrl,
            style: const TextStyle(color: _textPri, fontSize: 15),
            onChanged: (v) => setState(() => _destination = v.trim()),
            decoration: InputDecoration(
              hintText: 'e.g. Sigiriya, Mirissa, Kandy...',
              hintStyle:
                  const TextStyle(color: _textMuted, fontSize: 14),
              filled: false,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none),
              enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: _amber, width: 1.5),
              ),
              prefixIcon: const Icon(Icons.search_rounded,
                  color: _textSec, size: 20),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'POPULAR DESTINATIONS',
          style: TextStyle(
            color: _textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _popularDests.map((d) {
            final sel = _destination == d;
            return GestureDetector(
              onTap: () {
                setState(() => _destination = d);
                _destinationCtrl.text = d;
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: sel ? _amber.withValues(alpha: 0.28) : _surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: sel ? _amber : _border, width: sel ? 2.0 : 1),
                  boxShadow: sel ? [BoxShadow(color: _amber.withValues(alpha: 0.45), blurRadius: 12, spreadRadius: 1)] : [],
                ),
                child: Text(
                  d,
                  style: TextStyle(
                    color: sel ? _amber : _textSec,
                    fontSize: 13,
                    fontWeight:
                        sel ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  // ── Step: Interests ───────────────────────────────────────────────────────
  Widget _buildInterestsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        if (_interests.isNotEmpty) ...[
          Text(
            '${_interests.length} selected',
            style: const TextStyle(
                color: _teal, fontSize: 12, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 10),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 10,
          children: _interestOptions.map((opt) {
            final sel = _interests.contains(opt.$1);
            return GestureDetector(
              onTap: () => setState(() {
                sel ? _interests.remove(opt.$1) : _interests.add(opt.$1);
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: sel ? _teal.withValues(alpha: 0.28) : _surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: sel ? _teal : _border,
                    width: sel ? 2.0 : 1,
                  ),
                  boxShadow: sel ? [BoxShadow(color: _teal.withValues(alpha: 0.45), blurRadius: 12, spreadRadius: 1)] : [],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(opt.$2,
                        style: const TextStyle(fontSize: 15)),
                    const SizedBox(width: 6),
                    Text(
                      opt.$1,
                      style: TextStyle(
                        color: sel ? _teal : _textSec,
                        fontSize: 13,
                        fontWeight: sel ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  // ── Step: Start Location ──────────────────────────────────────────────────
  Widget _buildStartLocationStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        // GPS button — solid teal card, clearly visible
        GestureDetector(
          onTap: _fetchingGps ? null : _useCurrentLocation,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              color: _usingGpsLoc
                  ? _teal.withValues(alpha: 0.20)
                  : const Color(0xFF0D2A22),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _usingGpsLoc ? _teal : _teal.withValues(alpha: 0.75),
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 40, height: 40,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFF1A5C47),
                  ),
                  child: _fetchingGps
                      ? const Padding(
                          padding: EdgeInsets.all(10),
                          child: CircularProgressIndicator(
                              color: _teal, strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location_rounded,
                          color: _teal, size: 20),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _usingGpsLoc && _startLocation.isNotEmpty
                            ? _startLocation
                            : 'Use my current location',
                        style: const TextStyle(
                          color: _teal,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _fetchingGps
                            ? 'Detecting your GPS position...'
                            : _usingGpsLoc
                                ? 'GPS detected ✓  Tap to refresh'
                                : 'Tap to auto-detect your location',
                        style: const TextStyle(
                            color: _textSec, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (!_fetchingGps && _usingGpsLoc)
                  GestureDetector(
                    onTap: () => setState(() {
                      _startLocation = '';
                      _usingGpsLoc   = false;
                    }),
                    child: const Padding(
                      padding: EdgeInsets.only(left: 8),
                      child: Icon(Icons.close_rounded,
                          color: _textSec, size: 18),
                    ),
                  )
                else if (!_fetchingGps)
                  const Icon(Icons.chevron_right_rounded,
                      color: _teal, size: 24),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'OR SELECT YOUR CITY',
          style: TextStyle(
            color: _textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _locations.map((loc) {
            final sel = _startLocation == loc && !_usingGpsLoc;
            return GestureDetector(
              onTap: () => setState(() {
                _startLocation = loc;
                _usingGpsLoc   = false;
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: sel ? _amber.withValues(alpha: 0.28) : _surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: sel ? _amber : _border, width: sel ? 2.0 : 1),
                  boxShadow: sel ? [BoxShadow(color: _amber.withValues(alpha: 0.45), blurRadius: 12, spreadRadius: 1)] : [],
                ),
                child: Text(
                  loc,
                  style: TextStyle(
                    color: sel ? _amber : _textSec,
                    fontSize: 13,
                    fontWeight: sel ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  // ── Step: Duration ────────────────────────────────────────────────────────
  Widget _buildDurationStep() {
    return Column(
      children: [
        const SizedBox(height: 16),
        _buildDurationCard(
          value: 'half_day',
          emoji: '🌅',
          title: 'Half Day',
          subtitle: '4–5 hours of exploration',
          details: 'Morning or afternoon getaway',
        ),
        const SizedBox(height: 12),
        _buildDurationCard(
          value: 'full_day',
          emoji: '☀️',
          title: 'Full Day',
          subtitle: '8–10 hours — the full experience',
          details: 'Sunrise to sunset adventure',
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildDurationCard({
    required String value,
    required String emoji,
    required String title,
    required String subtitle,
    required String details,
  }) {
    final sel = _duration == value;
    return GestureDetector(
      onTap: () => setState(() => _duration = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: sel ? _amber.withValues(alpha: 0.28) : _surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: sel ? _amber : _border, width: sel ? 2.0 : 1),
          boxShadow: sel
              ? [BoxShadow(
                  color: _amber.withValues(alpha: 0.45),
                  blurRadius: 16,
                  spreadRadius: 1,
                  offset: const Offset(0, 2),
                )]
              : null,
        ),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 56, height: 56,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: sel ? _amber.withValues(alpha: 0.16) : _elevated,
              ),
              child: Center(
                  child: Text(emoji,
                      style: const TextStyle(fontSize: 26))),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: sel ? _textPri : _textSec,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: const TextStyle(
                          color: _textSec, fontSize: 13)),
                  const SizedBox(height: 2),
                  Text(details,
                      style: const TextStyle(
                          color: _textMuted, fontSize: 11)),
                ],
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: sel
                  ? const Icon(Icons.check_circle_rounded,
                      key: ValueKey('check'),
                      color: _amber, size: 24)
                  : const Icon(Icons.radio_button_unchecked,
                      key: ValueKey('empty'),
                      color: _border, size: 24),
            ),
          ],
        ),
      ),
    );
  }

  // ── Step: Budget ──────────────────────────────────────────────────────────
  Widget _buildBudgetStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(
              horizontal: 20, vertical: 20),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'BUDGET PER PERSON',
                style: TextStyle(
                  color: _textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _elevated,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _border),
                    ),
                    child: const Text(
                      'LKR',
                      style: TextStyle(
                          color: _amber,
                          fontSize: 13,
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _budgetCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                            RegExp(r'[0-9,]')),
                        _CurrencyFormatter(),
                      ],
                      style: const TextStyle(
                        color: _textPri,
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                      ),
                      decoration: const InputDecoration(
                        hintText: '0',
                        hintStyle: TextStyle(
                            color: _border, fontSize: 32),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                      onChanged: (v) {
                        final b = double.tryParse(
                                v.replaceAll(',', '')) ??
                            0;
                        setState(() => _budgetPerPerson = b);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            _budgetTile('Budget',    'LKR 1,500–3,000', Icons.savings_outlined,                   2000),
            const SizedBox(width: 8),
            _budgetTile('Mid-range', 'LKR 3,000–7,000', Icons.account_balance_wallet_outlined, 5000),
            const SizedBox(width: 8),
            _budgetTile('Premium',   'LKR 7,000+',      Icons.star_outline,                      10000),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _budgetTile(
      String label, String range, IconData icon, double val) {
    final sel = _budgetPerPerson == val;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => _budgetPerPerson = val);
          _budgetCtrl.text = _formatBudget(val);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          decoration: BoxDecoration(
            color: sel ? _amber.withValues(alpha: 0.28) : _surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: sel ? _amber : _border, width: sel ? 2.0 : 1),
            boxShadow: sel ? [BoxShadow(color: _amber.withValues(alpha: 0.45), blurRadius: 12, spreadRadius: 1)] : [],
          ),
          child: Column(
            children: [
              Icon(icon, color: sel ? _amber : _textSec, size: 18),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: sel ? _textPri : _textSec,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                range,
                style: const TextStyle(color: _textMuted, fontSize: 9),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Step: Transport — multi-select ────────────────────────────────────────
  Widget _buildTransportStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        if (_transports.isNotEmpty &&
            !(_transports.length == 1 &&
                _transports.contains('flexible'))) ...[
          Text(
            '${_transports.length} selected · Mix & match for the best experience',
            style: const TextStyle(
                color: _teal, fontSize: 12, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 12),
        ],
        ..._transportOptions.map((opt) {
          final sel = _transports.contains(opt.$1);
          return GestureDetector(
            onTap: () => _toggleTransport(opt.$1),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: sel ? _amber.withValues(alpha: 0.28) : _surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: sel ? _amber : _border,
                  width: sel ? 2.0 : 1,
                ),
                boxShadow: sel ? [BoxShadow(color: _amber.withValues(alpha: 0.45), blurRadius: 14, spreadRadius: 1)] : [],
              ),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 42, height: 42,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: sel
                          ? _amber.withValues(alpha: 0.18)
                          : _elevated,
                    ),
                    child: Icon(opt.$2,
                        color: sel ? _amber : _textSec, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          opt.$3,
                          style: TextStyle(
                            color: sel ? _textPri : _textSec,
                            fontSize: 14,
                            fontWeight: sel
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        Text(
                          opt.$4,
                          style: const TextStyle(
                              color: _textMuted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 22, height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: sel ? _amber : Colors.transparent,
                      border: Border.all(
                        color: sel ? _amber : _border,
                        width: 1.5,
                      ),
                    ),
                    child: sel
                        ? const Icon(Icons.check_rounded,
                            color: Colors.white, size: 13)
                        : null,
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
      ],
    );
  }

  // ── Generating screen ─────────────────────────────────────────────────────
  Widget _buildGeneratingScreen() {
    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF141B2D), _bg],
                stops: [0.0, 0.6],
              ),
            ),
          ),
          Positioned(
            top: -90, right: -90,
            child: Container(
              width: 300, height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  _amber.withValues(alpha: 0.10),
                  Colors.transparent,
                ]),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: _generationError != null
                    ? _buildErrorState()
                    : _buildLoadingState(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ScaleTransition(
          scale: _pulseAnim,
          child: Container(
            width: 110, height: 110,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                  colors: [Color(0xFFFFB347), _amber]),
              boxShadow: [
                BoxShadow(
                  color: _amber.withValues(alpha: 0.45),
                  blurRadius: 40,
                  spreadRadius: 4,
                ),
              ],
            ),
            child: const Icon(Icons.wb_sunny_outlined,
                color: Colors.white, size: 52),
          ),
        ),
        const SizedBox(height: 40),
        const Text(
          'Crafting your perfect day out',
          style: TextStyle(
              color: _textPri,
              fontSize: 22,
              fontWeight: FontWeight.w800),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        const Text(
          'Checking live weather · Finding best spots\nBuilding your personalised schedule',
          style: TextStyle(color: _textSec, fontSize: 13, height: 1.7),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildErrorState() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 88, height: 88,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.redAccent.withValues(alpha: 0.12),
            border: Border.all(
                color: Colors.redAccent.withValues(alpha: 0.30)),
          ),
          child: const Icon(Icons.error_outline_rounded,
              color: Colors.redAccent, size: 40),
        ),
        const SizedBox(height: 28),
        const Text(
          'Something went wrong',
          style: TextStyle(
              color: _textPri, fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Text(
          _generationError ?? '',
          style: const TextStyle(
              color: _textSec, fontSize: 13, height: 1.5),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 32),
        GestureDetector(
          onTap: _generateAndLaunch,
          child: Container(
            padding: const EdgeInsets.symmetric(
                horizontal: 32, vertical: 16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [_amber, Color(0xFFFFAA5A)]),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                    color: _amber.withValues(alpha: 0.28),
                    blurRadius: 12,
                    offset: const Offset(0, 4)),
              ],
            ),
            child: const Text(
              'Try Again',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => setState(
              () { _isGenerating = false; _generationError = null; }),
          child: const Text('Go back',
              style: TextStyle(color: _textSec, fontSize: 13)),
        ),
      ],
    );
  }
}
