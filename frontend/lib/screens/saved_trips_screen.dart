import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../l10n/app_localizations.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/itinerary_card.dart';

class SavedTripsScreen extends StatefulWidget {
  const SavedTripsScreen({super.key});

  @override
  State<SavedTripsScreen> createState() => _SavedTripsScreenState();
}

class _SavedTripsScreenState extends State<SavedTripsScreen> {
  List<Map<String, dynamic>> _trips = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _isLoading = true; _error = null; });
    try {
      final token = await AuthService.getToken();
      final raw = await ApiService.getSavedItineraries(token: token);
      if (mounted) {
        setState(() {
          _trips = raw.cast<Map<String, dynamic>>();
          _isLoading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _isLoading = false; });
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Connection error. Is the server running?';
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1320),
      appBar: _buildAppBar(),
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/other-fuctions-screen-bg.png',
              fit: BoxFit.cover,
            ),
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
          _buildBody(),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final loc = AppLocalizations.of(context);
    return AppBar(
      backgroundColor: const Color(0xFF141115),
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new,
            color: Color(0xFF33A1FD), size: 18),
        onPressed: () => Navigator.pop(context),
      ),
      title: Text(
        loc.savedTripsTitle,
        style: const TextStyle(
          color: Color(0xFFFDFFFC),
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh, color: Color(0xFF33A1FD), size: 20),
          onPressed: _load,
        ),
        const SizedBox(width: 4),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(
          height: 1,
          color: const Color(0xFF2176FF).withValues(alpha: 0.2),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF33A1FD)),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined,
                  color: Color(0xFF555555), size: 48),
              const SizedBox(height: 16),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(color: Color(0xFFCCCCCC), fontSize: 13),
              ),
              const SizedBox(height: 20),
              _retryButton(),
            ],
          ),
        ),
      );
    }

    if (_trips.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF40C9A2).withValues(alpha: 0.1),
                  border: Border.all(
                    color: const Color(0xFF40C9A2).withValues(alpha: 0.3),
                  ),
                ),
                child: const Icon(Icons.bookmark_outline,
                    color: Color(0xFF40C9A2), size: 32),
              ),
              const SizedBox(height: 18),
              Text(
                AppLocalizations.of(context).noSavedTrips,
                style: const TextStyle(
                    color: Color(0xFFFDFFFC),
                    fontSize: 16,
                    fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text(
                'Generate an itinerary and tap Save Trip to store it here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Color(0xFF888888), fontSize: 13, height: 1.5),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: const Color(0xFF33A1FD),
      backgroundColor: const Color(0xFF1A2035),
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        itemCount: _trips.length,
        itemBuilder: (_, i) => _buildTripTile(_trips[i]),
      ),
    );
  }

  Widget _buildTripTile(Map<String, dynamic> summary) {
    final id = summary['id'] as int;
    final days = summary['days'] as int? ?? 0;
    final start = summary['start_location'] as String? ?? '—';
    final total = (summary['total_cost_lkr'] as num?)?.toDouble() ?? 0;
    final remaining = (summary['remaining_budget_lkr'] as num?)?.toDouble() ?? 0;
    final isOver = remaining < 0;
    final createdAt = summary['created_at'] as String? ?? '';

    return GestureDetector(
      onTap: () => _openDetail(id),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF1A2035),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isOver
                ? Colors.redAccent.withValues(alpha: 0.4)
                : const Color(0xFF2176FF).withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF2176FF).withValues(alpha: 0.12),
              ),
              child: Center(
                child: Text(
                  '$days',
                  style: const TextStyle(
                    color: Color(0xFF33A1FD),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$days-day trip from $start',
                    style: const TextStyle(
                      color: Color(0xFFFDFFFC),
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'LKR ${_fmt(total)}  •  ${isOver ? "Over budget" : "LKR ${_fmt(remaining)} left"}',
                    style: TextStyle(
                      color: isOver ? Colors.redAccent : const Color(0xFF40C9A2),
                      fontSize: 11,
                    ),
                  ),
                  if (createdAt.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      _formatDate(createdAt),
                      style: const TextStyle(
                          color: Color(0xFF555555), fontSize: 10),
                    ),
                  ],
                ],
              ),
            ),
            // Share summary directly from the list
            GestureDetector(
              onTap: () => Share.share(
                _buildSummaryShareText(
                  days: days,
                  start: start,
                  total: total,
                  remaining: remaining,
                  createdAt: createdAt,
                ),
                subject: 'My $days-Day Sri Lanka Trip — TravelLanka',
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: Icon(
                  Icons.ios_share_outlined,
                  color: const Color(0xFF33A1FD).withValues(alpha: 0.7),
                  size: 18,
                ),
              ),
            ),
            const SizedBox(width: 2),
            const Icon(Icons.chevron_right,
                color: Color(0xFF444444), size: 20),
          ],
        ),
      ),
    );
  }

  String _buildSummaryShareText({
    required int days,
    required String start,
    required double total,
    required double remaining,
    required String createdAt,
  }) {
    final isOver = remaining < 0;
    final buf = StringBuffer();
    buf.writeln('🗺️ My $days-Day Sri Lanka Trip from $start');
    buf.writeln('━' * 36);
    buf.writeln('💰 Total: LKR ${_fmt(total)}');
    if (isOver) {
      buf.writeln('⚠️  Over budget by LKR ${_fmt(remaining.abs())}');
    } else {
      buf.writeln('✅ LKR ${_fmt(remaining)} remaining');
    }
    if (createdAt.isNotEmpty) {
      buf.writeln('📅 Planned on ${_formatDate(createdAt)}');
    }
    buf.writeln();
    buf.writeln('━' * 36);
    buf.write('Generated with TravelLanka 🇱🇰');
    return buf.toString();
  }

  void _openDetail(int id) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => _SavedTripDetailScreen(id: id)),
    );
  }

  Widget _retryButton() {
    return GestureDetector(
      onTap: _load,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF2176FF).withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: const Color(0xFF2176FF).withValues(alpha: 0.5)),
        ),
        child: const Text('Retry',
            style: TextStyle(color: Color(0xFF33A1FD), fontSize: 13)),
      ),
    );
  }

  String _fmt(double v) => v
      .toStringAsFixed(0)
      .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');

  String _formatDate(String iso) {
    try {
      final dt = DateTime.parse(iso).toLocal();
      return '${dt.day}/${dt.month}/${dt.year}';
    } catch (_) {
      return iso;
    }
  }
}

// ── Detail screen ─────────────────────────────────────────────────────────────

class _SavedTripDetailScreen extends StatefulWidget {
  final int id;
  const _SavedTripDetailScreen({required this.id});

  @override
  State<_SavedTripDetailScreen> createState() => _SavedTripDetailScreenState();
}

class _SavedTripDetailScreenState extends State<_SavedTripDetailScreen> {
  Map<String, dynamic>? _detail;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _isLoading = true; _error = null; });
    try {
      final token = await AuthService.getToken();
      final raw = await ApiService.getSavedItinerary(widget.id, token: token);
      if (mounted) {
        setState(() {
          _detail = _normalise(raw);
          _isLoading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _isLoading = false; });
    } catch (_) {
      if (mounted) setState(() { _error = 'Connection error.'; _isLoading = false; });
    }
  }

  // Saved detail uses days_plan key instead of days; normalise for ItineraryCard.
  Map<String, dynamic> _normalise(Map<String, dynamic> raw) {
    final daysPlan = raw['days_plan'] as List?;
    final breakdown = raw['cost_breakdown'] as Map<String, dynamic>?;
    return {
      'days': daysPlan ?? [],
      'legs': raw['legs'] ?? [],
      'total_cost_lkr': raw['total_cost_lkr'],
      'remaining_budget_lkr': raw['remaining_budget_lkr'],
      'cost_breakdown': breakdown,
      'feedback': raw['notes'],
    };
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
          icon: const Icon(Icons.arrow_back_ios_new,
              color: Color(0xFF33A1FD), size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _detail != null
              ? '${(_detail!['days'] as List).length}-Day Trip'
              : 'Trip Details',
          style: const TextStyle(
              color: Color(0xFFFDFFFC),
              fontSize: 16,
              fontWeight: FontWeight.w700),
        ),
        actions: [
          if (_detail != null)
            IconButton(
              icon: const Icon(Icons.ios_share_outlined,
                  color: Color(0xFF33A1FD), size: 20),
              tooltip: 'Share itinerary',
              onPressed: () => Share.share(
                ItineraryCard.buildShareText(_detail!),
                subject: 'My Sri Lanka Itinerary — TravelLanka',
              ),
            ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: const Color(0xFF2176FF).withValues(alpha: 0.2),
          ),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
          child: CircularProgressIndicator(color: Color(0xFF33A1FD)));
    }
    if (_error != null) {
      return Center(
        child: Text(_error!,
            style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 13)),
      );
    }
    if (_detail == null) return const SizedBox();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: ItineraryCard(data: _detail!),
    );
  }
}
