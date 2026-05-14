import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../l10n/app_localizations.dart';
import '../services/api_service.dart';
import 'nearby_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  List<Map<String, dynamic>> _all = [];
  List<Map<String, dynamic>> _filtered = [];
  bool _isLoading = true;
  String? _error;
  String _search = '';
  String _activeTag = 'All';

  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _isLoading = true; _error = null; });
    try {
      final raw = await ApiService.getDestinations();
      if (!mounted) return;
      final list = raw.cast<Map<String, dynamic>>();
      setState(() {
        _all = list;
        _filtered = list;
        _isLoading = false;
      });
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

  Set<String> get _allTags {
    final tags = <String>{'All'};
    for (final d in _all) {
      final raw = d['tags'] as String? ?? '';
      for (final t in raw.split(',')) {
        final trimmed = t.trim();
        if (trimmed.isNotEmpty) tags.add(_capitalise(trimmed));
      }
    }
    return tags;
  }

  void _applyFilter() {
    final q = _search.toLowerCase();
    setState(() {
      _filtered = _all.where((d) {
        final name = (d['name'] as String? ?? '').toLowerCase();
        final region = (d['region'] as String? ?? '').toLowerCase();
        final tags = (d['tags'] as String? ?? '').toLowerCase();
        final matchesSearch =
            q.isEmpty || name.contains(q) || region.contains(q);
        final matchesTag = _activeTag == 'All' ||
            tags.contains(_activeTag.toLowerCase());
        return matchesSearch && matchesTag;
      }).toList();
    });
  }

  String _capitalise(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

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
        loc.exploreTitle,
        style: const TextStyle(
          color: Color(0xFFFDFFFC),
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(
            height: 1,
            color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
          child: CircularProgressIndicator(color: Color(0xFF33A1FD)));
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
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Color(0xFFCCCCCC), fontSize: 13)),
              const SizedBox(height: 20),
              _retryButton(),
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        _buildSearchBar(),
        _buildTagFilter(),
        Expanded(child: _buildGrid()),
      ],
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: TextField(
        controller: _searchController,
        style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 14),
        onChanged: (v) {
          _search = v;
          _applyFilter();
        },
        decoration: InputDecoration(
          hintText: 'Search destinations…',
          hintStyle: const TextStyle(color: Color(0xFF666666), fontSize: 13),
          prefixIcon:
              const Icon(Icons.search, color: Color(0xFF555555), size: 20),
          suffixIcon: _search.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.close,
                      color: Color(0xFF555555), size: 18),
                  onPressed: () {
                    _searchController.clear();
                    _search = '';
                    _applyFilter();
                  },
                )
              : null,
          filled: true,
          fillColor: const Color(0xFF1A2035),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(
                color: const Color(0xFF2176FF).withValues(alpha: 0.25)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF33A1FD), width: 1.2),
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
      ),
    );
  }

  Widget _buildTagFilter() {
    final tags = _allTags.toList()..sort((a, b) => a == 'All' ? -1 : a.compareTo(b));
    return SizedBox(
      height: 40,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: tags.length,
        itemBuilder: (_, i) {
          final tag = tags[i];
          final selected = _activeTag == tag;
          return GestureDetector(
            onTap: () {
              setState(() => _activeTag = tag);
              _applyFilter();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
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
              child: Text(
                tag,
                style: TextStyle(
                  color:
                      selected ? Colors.white : const Color(0xFF888888),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildGrid() {
    if (_filtered.isEmpty) {
      return const Center(
        child: Text(
          'No destinations match your search.',
          style: TextStyle(color: Color(0xFF888888), fontSize: 13),
        ),
      );
    }
    return RefreshIndicator(
      color: const Color(0xFF33A1FD),
      backgroundColor: const Color(0xFF1A2035),
      onRefresh: _load,
      child: GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.82,
        ),
        itemCount: _filtered.length,
        itemBuilder: (_, i) => _buildDestCard(_filtered[i]),
      ),
    );
  }

  Widget _buildDestCard(Map<String, dynamic> dest) {
    final name = dest['name'] as String? ?? '—';
    final region = dest['region'] as String? ?? '';
    final rating = (dest['rating'] as num?)?.toDouble();
    final photoUrl = dest['photo_url'] as String?;

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => _DestinationDetailScreen(dest: dest),
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1A2035),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: const Color(0xFF2176FF).withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(16)),
                child: photoUrl != null && photoUrl.isNotEmpty
                    ? Image.network(
                        photoUrl,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        errorBuilder: (_, _, _) => _photoPlaceholder(name),
                      )
                    : _photoPlaceholder(name),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFFDFFFC),
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    region,
                    style: const TextStyle(
                        color: Color(0xFF888888), fontSize: 11),
                  ),
                  if (rating != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.star_rounded,
                            color: Color(0xFFFFD700), size: 13),
                        const SizedBox(width: 3),
                        Text(
                          rating.toStringAsFixed(1),
                          style: const TextStyle(
                              color: Color(0xFFCCCCCC), fontSize: 11),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _photoPlaceholder(String name) {
    return Container(
      color: const Color(0xFF2176FF).withValues(alpha: 0.08),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.landscape_outlined,
                color: Color(0xFF2176FF), size: 32),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                name,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(
                    color: Color(0xFF555555), fontSize: 10),
              ),
            ),
          ],
        ),
      ),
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
}

// ── Destination detail ────────────────────────────────────────────────────────

class _DestinationDetailScreen extends StatefulWidget {
  final Map<String, dynamic> dest;
  const _DestinationDetailScreen({required this.dest});

  @override
  State<_DestinationDetailScreen> createState() =>
      _DestinationDetailScreenState();
}

class _DestinationDetailScreenState extends State<_DestinationDetailScreen> {
  List<Map<String, dynamic>> _attractions = [];
  bool _loadingAttractions = true;
  Map<String, dynamic>? _placeInfo;
  bool _loadingInfo = true;

  @override
  void initState() {
    super.initState();
    _loadAttractions();
    _loadPlaceInfo();
  }

  Future<void> _loadAttractions() async {
    try {
      final id = widget.dest['id'] as int;
      final raw = await ApiService.getAttractions(id);
      if (mounted) {
        setState(() {
          _attractions = raw.cast<Map<String, dynamic>>();
          _loadingAttractions = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingAttractions = false);
    }
  }

  Future<void> _loadPlaceInfo() async {
    final name = widget.dest['name'] as String? ?? '';
    try {
      final info = await ApiService.getPlaceInfo(name);
      if (mounted) setState(() { _placeInfo = info; _loadingInfo = false; });
    } catch (_) {
      if (mounted) setState(() => _loadingInfo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dest = widget.dest;
    final name = dest['name'] as String? ?? '—';
    final region = dest['region'] as String? ?? '';
    final rating = (dest['rating'] as num?)?.toDouble();
    final photoUrl = dest['photo_url'] as String?;
    final tags = (dest['tags'] as String? ?? '')
        .split(',')
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList();

    // Prefer DB description; fall back to Gemini-generated
    final description = (dest['description'] as String?)?.isNotEmpty == true
        ? dest['description'] as String
        : _placeInfo?['description'] as String?;

    final destLat = (dest['lat'] as num?)?.toDouble();
    final destLng = (dest['lng'] as num?)?.toDouble();

    return Scaffold(
      backgroundColor: const Color(0xFF0E1320),
      floatingActionButton: destLat != null && destLng != null
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => NearbyScreen(
                    lat: destLat,
                    lng: destLng,
                    locationName: name,
                  ),
                ),
              ),
              backgroundColor: const Color(0xFF2176FF),
              elevation: 4,
              icon: const Icon(Icons.place_outlined,
                  color: Colors.white, size: 18),
              label: const Text('Nearby',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700)),
            )
          : null,
      body: CustomScrollView(
        slivers: [
          _buildHeroAppBar(name, region, photoUrl),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (rating != null) _buildRatingRow(rating),
                  if (tags.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _buildTagsRow(tags),
                  ],
                  if (description != null && description.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _buildDescription(description),
                  ],
                  // Place intelligence section
                  if (_loadingInfo)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: LinearProgressIndicator(color: Color(0xFF2176FF), backgroundColor: Color(0xFF1A2035)),
                    )
                  else if (_placeInfo != null) ...[
                    const SizedBox(height: 16),
                    _buildPlaceIntelligence(_placeInfo!),
                  ],
                  const SizedBox(height: 20),
                  _buildAttractionsSection(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceIntelligence(Map<String, dynamic> info) {
    final cultural = info['cultural_info'] as String?;
    final bestTime = info['best_time'] as String?;
    final tips = info['tips'] as String?;
    final wikiLink = info['wiki_link'] as String?;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (cultural != null && cultural.isNotEmpty)
          _infoCard(Icons.account_balance_outlined, const Color(0xFFFFB347), 'Cultural & Historical', cultural),
        if (bestTime != null && bestTime.isNotEmpty) ...[
          const SizedBox(height: 10),
          _infoCard(Icons.wb_sunny_outlined, const Color(0xFF40C9A2), 'Best Time to Visit', bestTime),
        ],
        if (tips != null && tips.isNotEmpty) ...[
          const SizedBox(height: 10),
          _infoCard(Icons.lightbulb_outline, const Color(0xFF33A1FD), 'Traveller Tips', tips),
        ],
        if (wikiLink != null && wikiLink.isNotEmpty) ...[
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () async {
              final uri = Uri.tryParse(wikiLink);
              if (uri != null && await canLaunchUrl(uri)) launchUrl(uri, mode: LaunchMode.externalApplication);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFF2176FF).withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF2176FF).withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.open_in_new, color: Color(0xFF33A1FD), size: 14),
                  SizedBox(width: 8),
                  Text('View on Wikipedia', style: TextStyle(color: Color(0xFF33A1FD), fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _infoCard(IconData icon, Color color, String label, String body) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 15),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(body, style: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 12, height: 1.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroAppBar(String name, String region, String? photoUrl) {
    return SliverAppBar(
      expandedHeight: 220,
      pinned: true,
      backgroundColor: const Color(0xFF141115),
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFF000000).withValues(alpha: 0.5),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.arrow_back_ios_new,
              color: Colors.white, size: 16),
        ),
        onPressed: () => Navigator.pop(context),
      ),
      flexibleSpace: FlexibleSpaceBar(
        title: Text(
          name,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
          ),
        ),
        background: photoUrl != null && photoUrl.isNotEmpty
            ? Image.network(photoUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _heroBg(name))
            : _heroBg(name),
      ),
    );
  }

  Widget _heroBg(String name) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF1A2A40), Color(0xFF141115)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.landscape_outlined,
                color: Color(0xFF2176FF), size: 48),
            const SizedBox(height: 8),
            Text(name,
                style: const TextStyle(
                    color: Color(0xFF555555), fontSize: 14)),
          ],
        ),
      ),
    );
  }

  Widget _buildRatingRow(double rating) {
    return Row(
      children: [
        ...List.generate(5, (i) {
          if (i < rating.floor()) {
            return const Icon(Icons.star_rounded,
                color: Color(0xFFFFD700), size: 18);
          } else if (i < rating) {
            return const Icon(Icons.star_half_rounded,
                color: Color(0xFFFFD700), size: 18);
          } else {
            return const Icon(Icons.star_outline_rounded,
                color: Color(0xFF444444), size: 18);
          }
        }),
        const SizedBox(width: 8),
        Text(
          rating.toStringAsFixed(1),
          style: const TextStyle(
              color: Color(0xFFCCCCCC),
              fontSize: 14,
              fontWeight: FontWeight.w700),
        ),
      ],
    );
  }

  Widget _buildTagsRow(List<String> tags) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: tags.map((t) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0xFF2176FF).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: const Color(0xFF2176FF).withValues(alpha: 0.35)),
          ),
          child: Text(t,
              style: const TextStyle(
                  color: Color(0xFF33A1FD), fontSize: 11)),
        );
      }).toList(),
    );
  }

  Widget _buildDescription(String text) {
    return Text(
      text,
      style: const TextStyle(
          color: Color(0xFFCCCCCC), fontSize: 13, height: 1.6),
    );
  }

  Widget _buildAttractionsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'ATTRACTIONS',
          style: TextStyle(
            color: Color(0xFF888888),
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
        const SizedBox(height: 10),
        if (_loadingAttractions)
          const Center(
              child: CircularProgressIndicator(color: Color(0xFF33A1FD)))
        else if (_attractions.isEmpty)
          const Text(
            'No attractions listed for this destination.',
            style: TextStyle(color: Color(0xFF555555), fontSize: 13),
          )
        else
          ..._attractions.map(_buildAttractionTile),
      ],
    );
  }

  Widget _buildAttractionTile(Map<String, dynamic> a) {
    final name = a['name'] as String? ?? '—';
    final category = a['category'] as String?;
    final rating = (a['rating'] as num?)?.toDouble();
    final entryFee = (a['entry_fee_lkr'] as num?)?.toDouble();
    final visitMin = a['avg_visit_minutes'] as int?;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1A2035),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: const Color(0xFF2176FF).withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF40C9A2).withValues(alpha: 0.1),
            ),
            child: const Icon(Icons.attractions_outlined,
                color: Color(0xFF40C9A2), size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: const TextStyle(
                        color: Color(0xFFFDFFFC),
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 3),
                Row(
                  children: [
                    if (category != null)
                      _chip(category, const Color(0xFF2176FF)),
                    if (rating != null) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.star_rounded,
                          color: Color(0xFFFFD700), size: 12),
                      const SizedBox(width: 2),
                      Text(rating.toStringAsFixed(1),
                          style: const TextStyle(
                              color: Color(0xFFCCCCCC), fontSize: 11)),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (entryFee != null && entryFee > 0)
                Text(
                  'LKR ${entryFee.toStringAsFixed(0)}',
                  style: const TextStyle(
                      color: Color(0xFF40C9A2),
                      fontSize: 11,
                      fontWeight: FontWeight.w600),
                ),
              if (visitMin != null)
                Text(
                  '~$visitMin min',
                  style: const TextStyle(
                      color: Color(0xFF666666), fontSize: 10),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(label,
          style: TextStyle(color: color, fontSize: 10)),
    );
  }
}
