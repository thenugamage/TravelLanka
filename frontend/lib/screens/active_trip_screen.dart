import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/itinerary_card.dart';
import 'chat_screen.dart';

class ActiveTripScreen extends StatefulWidget {
  const ActiveTripScreen({super.key});

  @override
  State<ActiveTripScreen> createState() => _ActiveTripScreenState();
}

class _ActiveTripScreenState extends State<ActiveTripScreen> {
  bool _loading = true;
  bool _completing = false;
  Map<String, dynamic>? _itinerary;
  Map<String, dynamic>? _userProfile;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; });
    try {
      final token = await AuthService.getToken();
      if (token == null || token.isEmpty) {
        setState(() { _loading = false; });
        return;
      }
      final session = await ApiService.getActiveTrip(token: token);
      if (mounted) {
        setState(() {
          _itinerary   = session?['itinerary']    as Map<String, dynamic>?;
          _userProfile = session?['user_profile'] as Map<String, dynamic>?;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() { _loading = false; });
    }
  }

  Future<void> _markCompleted() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A2035),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Mark Trip as Completed?',
            style: TextStyle(color: Color(0xFFFDFFFC), fontSize: 16, fontWeight: FontWeight.w700)),
        content: const Text(
          'This will clear your active trip session. Your manually saved trips are not affected.',
          style: TextStyle(color: Color(0xFFCCCCCC), fontSize: 13, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: Color(0xFF888888))),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Complete Trip',
                style: TextStyle(color: Color(0xFF40C9A2), fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _completing = true);
    try {
      final token = await AuthService.getToken();
      if (token != null) await ApiService.clearActiveTrip(token: token);
      if (mounted) {
        setState(() { _itinerary = null; _userProfile = null; _completing = false; });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Trip completed! Hope you had an amazing journey. 🎉'),
            backgroundColor: Color(0xFF40C9A2),
          ),
        );
      }
    } catch (_) {
      if (mounted) setState(() => _completing = false);
    }
  }

  String _fmt(num v) {
    if (v >= 1000000) return '${(v / 1000000).toStringAsFixed(1)}M';
    if (v >= 1000) return '${(v / 1000).round()}K';
    return v.round().toString();
  }

  @override
  Widget build(BuildContext context) {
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
        title: const Text(
          'Ongoing Trip',
          style: TextStyle(color: Color(0xFFFDFFFC), fontSize: 16, fontWeight: FontWeight.w700),
        ),
        actions: [
          if (_itinerary != null)
            IconButton(
              icon: const Icon(Icons.chat_outlined, color: Color(0xFF33A1FD), size: 20),
              tooltip: 'Continue in Chat',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ChatScreen()),
              ).then((_) => _load()),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
        ),
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset('assets/images/other-fuctions-screen-bg.png', fit: BoxFit.cover),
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
          _loading
              ? const Center(child: CircularProgressIndicator(color: Color(0xFF33A1FD)))
              : _itinerary == null
                  ? _buildEmpty()
                  : _buildContent(),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72, height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF1A2035),
                border: Border.all(color: const Color(0xFF2E3A50)),
              ),
              child: const Icon(Icons.flight_takeoff_rounded, color: Color(0xFF444466), size: 32),
            ),
            const SizedBox(height: 20),
            const Text('No Active Trip',
                style: TextStyle(color: Color(0xFFDDDDDD), fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            const Text(
              'You don\'t have an ongoing trip right now.\nStart planning one from the home screen!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF888888), fontSize: 13, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent() {
    final trip = _itinerary!;
    final days    = (trip['days'] as List?)?.length ?? trip['total_days'] ?? 0;
    final start   = trip['start_location'] ?? _userProfile?['start_location'] ?? '';
    final budget  = (trip['total_cost_lkr'] as num?)?.toDouble();
    final remaining = (trip['remaining_budget_lkr'] as num?)?.toDouble();
    final accommodation = _userProfile?['accommodation'] ?? '';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      children: [
        // ── Status banner ────────────────────────────────────────────────
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF0D1829),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.65), width: 1.5),
            boxShadow: [BoxShadow(
              color: const Color(0xFF2176FF).withValues(alpha: 0.18),
              blurRadius: 14, offset: const Offset(0, 4),
            )],
          ),
          child: Row(children: [
            Container(
              width: 42, height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF2176FF).withValues(alpha: 0.18),
              ),
              child: const Icon(Icons.flight_takeoff_rounded, color: Color(0xFF33A1FD), size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Trip In Progress',
                  style: TextStyle(color: Color(0xFF33A1FD), fontSize: 12, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(
                [if (start.isNotEmpty) start, '$days days'].join(' · '),
                style: const TextStyle(color: Color(0xFFDDDDDD), fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ])),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF40C9A2).withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF40C9A2).withValues(alpha: 0.55)),
              ),
              child: const Text('ACTIVE',
                  style: TextStyle(color: Color(0xFF40C9A2), fontSize: 10, fontWeight: FontWeight.w800)),
            ),
          ]),
        ),

        const SizedBox(height: 12),

        // ── Stats row ────────────────────────────────────────────────────
        Row(children: [
          _statChip(Icons.calendar_today_outlined, '$days days',    const Color(0xFF33A1FD)),
          const SizedBox(width: 8),
          if (budget != null)
            _statChip(Icons.account_balance_wallet_outlined, 'LKR ${_fmt(budget)}', const Color(0xFF40C9A2)),
          if (budget != null) const SizedBox(width: 8),
          if (remaining != null)
            _statChip(Icons.savings_outlined, 'Left: LKR ${_fmt(remaining)}', const Color(0xFFFFBE0B)),
        ]),

        if (accommodation.toString().isNotEmpty) ...[
          const SizedBox(height: 8),
          _statChip(Icons.hotel_outlined, accommodation.toString(), const Color(0xFFE040FB)),
        ],

        const SizedBox(height: 16),

        // ── Itinerary card ───────────────────────────────────────────────
        ItineraryCard(data: trip, isReplan: false),

        const SizedBox(height: 20),

        // ── Action buttons ───────────────────────────────────────────────
        GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ChatScreen()),
          ).then((_) => _load()),
          child: Container(
            width: double.infinity,
            height: 52,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF2176FF), Color(0xFF33A1FD)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1.2),
              boxShadow: [BoxShadow(
                color: const Color(0xFF2176FF).withValues(alpha: 0.35),
                blurRadius: 14, offset: const Offset(0, 4),
              )],
            ),
            child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.chat_outlined, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Text('Continue Planning in Chat',
                  style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),

        const SizedBox(height: 10),

        GestureDetector(
          onTap: _completing ? null : _markCompleted,
          child: Container(
            width: double.infinity,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFF141E2A),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF40C9A2).withValues(alpha: 0.55)),
            ),
            child: _completing
                ? const Center(child: SizedBox(width: 20, height: 20,
                    child: CircularProgressIndicator(color: Color(0xFF40C9A2), strokeWidth: 2)))
                : const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.check_circle_outline, color: Color(0xFF40C9A2), size: 18),
                    SizedBox(width: 8),
                    Text('Mark Trip as Completed',
                        style: TextStyle(color: Color(0xFF40C9A2), fontSize: 14, fontWeight: FontWeight.w600)),
                  ]),
          ),
        ),
      ],
    );
  }

  Widget _statChip(IconData icon, String label, Color color) {
    return Flexible(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: const Color(0xFF0D1829),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.55)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: color, size: 12),
          const SizedBox(width: 5),
          Flexible(child: Text(label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600))),
        ]),
      ),
    );
  }
}
