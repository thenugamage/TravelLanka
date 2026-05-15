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
        backgroundColor: const Color(0xFF141C2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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
      backgroundColor: const Color(0xFF080D1A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A0F1E),
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            margin: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.06),
              border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
            ),
            child: const Icon(Icons.arrow_back_ios_new, color: Color(0xFFCCCCCC), size: 14),
          ),
        ),
        title: const Text(
          'Active Trip',
          style: TextStyle(
            color: Color(0xFFFDFFFC),
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          if (_itinerary != null)
            Padding(
              padding: const EdgeInsets.only(right: 14, top: 11, bottom: 11),
              child: GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ChatScreen()),
                ).then((_) => _load()),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF2176FF), Color(0xFF33A1FD)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF2176FF).withValues(alpha: 0.35),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.chat_bubble_outline_rounded, color: Colors.white, size: 12),
                    SizedBox(width: 5),
                    Text(
                      'Chat',
                      style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ]),
                ),
              ),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: Colors.white.withValues(alpha: 0.05)),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF33A1FD)))
          : _itinerary == null
              ? _buildEmpty()
              : _buildContent(),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF141C2E),
                border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.22)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF2176FF).withValues(alpha: 0.12),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const Icon(Icons.flight_takeoff_rounded, color: Color(0xFF33A1FD), size: 36),
            ),
            const SizedBox(height: 24),
            const Text(
              'No Active Trip',
              style: TextStyle(
                color: Color(0xFFFDFFFC),
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'You don\'t have an ongoing trip right now.\nStart planning one from the home screen!',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF6B7A99), fontSize: 14, height: 1.6),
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
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
      children: [
        // ── Hero status card ─────────────────────────────────────────────
        Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0D1829), Color(0xFF0F2040)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.18)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2176FF).withValues(alpha: 0.16),
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF40C9A2).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF40C9A2).withValues(alpha: 0.45)),
                  ),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.circle, color: Color(0xFF40C9A2), size: 6),
                    SizedBox(width: 5),
                    Text(
                      'LIVE',
                      style: TextStyle(
                        color: Color(0xFF40C9A2),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                      ),
                    ),
                  ]),
                ),
                const Spacer(),
                const Icon(Icons.flight_takeoff_rounded, color: Color(0xFF33A1FD), size: 22),
              ]),
              const SizedBox(height: 16),
              if (start.toString().isNotEmpty)
                Text(
                  start.toString(),
                  style: const TextStyle(
                    color: Color(0xFFFDFFFC),
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                    height: 1.2,
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                '$days-day journey · Sri Lanka',
                style: const TextStyle(color: Color(0xFF6B7A99), fontSize: 13, height: 1.4),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        // ── Stats row ────────────────────────────────────────────────────
        Row(children: [
          _statChip(Icons.calendar_today_outlined, '$days days', const Color(0xFF33A1FD)),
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

        const SizedBox(height: 20),

        // ── Itinerary card ───────────────────────────────────────────────
        ItineraryCard(data: trip, isReplan: false),

        const SizedBox(height: 24),

        // ── Continue Planning in Chat ────────────────────────────────────
        GestureDetector(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ChatScreen()),
          ).then((_) => _load()),
          child: Container(
            width: double.infinity,
            height: 54,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF2176FF), Color(0xFF33A1FD)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.circular(17),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2176FF).withValues(alpha: 0.42),
                  blurRadius: 20,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.chat_bubble_outline_rounded, color: Colors.white, size: 18),
              SizedBox(width: 10),
              Text(
                'Continue Planning in Chat',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                ),
              ),
            ]),
          ),
        ),

        const SizedBox(height: 10),

        // ── Mark as Completed ────────────────────────────────────────────
        GestureDetector(
          onTap: _completing ? null : _markCompleted,
          child: Container(
            width: double.infinity,
            height: 50,
            decoration: BoxDecoration(
              color: const Color(0xFF0D1829),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: const Color(0xFF40C9A2).withValues(alpha: 0.38)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: _completing
                ? const Center(child: SizedBox(width: 20, height: 20,
                    child: CircularProgressIndicator(color: Color(0xFF40C9A2), strokeWidth: 2)))
                : const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.check_circle_outline_rounded, color: Color(0xFF40C9A2), size: 18),
                    SizedBox(width: 8),
                    Text(
                      'Mark Trip as Completed',
                      style: TextStyle(
                        color: Color(0xFF40C9A2),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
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
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.22)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: color, size: 12),
          const SizedBox(width: 5),
          Flexible(child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
          )),
        ]),
      ),
    );
  }
}
