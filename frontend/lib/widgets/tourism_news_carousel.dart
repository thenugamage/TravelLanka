import 'dart:async';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';

// ── Data model ────────────────────────────────────────────────────────────────

class _NewsItem {
  final String title;
  final String date;
  final String summary;
  final String imageUrl;
  final String sourceUrl;

  const _NewsItem({
    required this.title,
    required this.date,
    required this.summary,
    required this.imageUrl,
    required this.sourceUrl,
  });

  factory _NewsItem.fromJson(Map<String, dynamic> j) => _NewsItem(
    title: j['title'] as String? ?? '',
    date: j['date'] as String? ?? '',
    summary: j['summary'] as String? ?? '',
    imageUrl: j['image_url'] as String? ?? '',
    sourceUrl: j['source_url'] as String? ?? '',
  );
}

// ── Widget ────────────────────────────────────────────────────────────────────

class TourismNewsCarousel extends StatefulWidget {
  const TourismNewsCarousel({super.key});

  @override
  State<TourismNewsCarousel> createState() => _TourismNewsCarouselState();
}

class _TourismNewsCarouselState extends State<TourismNewsCarousel> {
  // Large base index enables backward-swipe without hitting 0.
  static const int _kBase = 50000;

  List<_NewsItem> _items = [];
  bool _loading = true;
  String? _error;

  late PageController _pageCtrl;
  Timer? _autoTimer;
  int _currentPage = _kBase;

  @override
  void initState() {
    super.initState();
    _pageCtrl = PageController(initialPage: _kBase, viewportFraction: 0.88);
    _pageCtrl.addListener(_onScroll);
    _fetchNews();
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    _pageCtrl.removeListener(_onScroll);
    _pageCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    final p = _pageCtrl.page?.round() ?? _kBase;
    if (p != _currentPage) {
      setState(() => _currentPage = p);
    }
  }

  Future<void> _fetchNews() async {
    try {
      final raw = await ApiService.getNewsItems();
      if (!mounted) return;
      final items = raw.map(_NewsItem.fromJson).toList();
      setState(() {
        _items = items;
        _loading = false;
      });
      _startAutoScroll();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _startAutoScroll() {
    _autoTimer?.cancel();
    _autoTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || _items.isEmpty) return;
      final next = (_pageCtrl.page?.round() ?? _kBase) + 1;
      _pageCtrl.animateToPage(
        next,
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeInOut,
      );
    });
  }

  // Pause auto-scroll during manual drag, restart after.
  void _onPanDown(_) => _autoTimer?.cancel();
  void _onPanEnd(_) => _startAutoScroll();

  int get _dotIndex =>
      _items.isEmpty ? 0 : (_currentPage - _kBase) % _items.length;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Section header ────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.only(left: 4, right: 20),
          child: Row(
            children: [
              const Text(
                'TOURISM NEWS',
                style: TextStyle(
                  color: Color.fromARGB(255, 0, 0, 0),
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Divider(
                  color: Color(0xFF2A3350),
                  height: 3,
                  thickness: 2,
                ),
              ),
              if (!_loading && _items.isNotEmpty) ...[
                const SizedBox(width: 8),
                Stack(
                  children: [
                    Text(
                      'LIVE',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                        foreground: Paint()
                          ..style = PaintingStyle.stroke
                          ..strokeWidth = 2.5
                          ..color = Colors.black,
                      ),
                    ),
                    Text(
                      'LIVE',
                      style: TextStyle(
                        color: const Color(0xFF00E676),
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                        shadows: [
                          Shadow(
                            color: const Color(0xFF00E676),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 4),
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF00E676),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF00E676).withValues(alpha: 0.8),
                        blurRadius: 8,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 12),

        // ── Carousel ──────────────────────────────────────────────────────
        SizedBox(
          height: 250,
          child: _loading
              ? _buildShimmer()
              : _error != null
              ? _buildError()
              : _items.isEmpty
              ? _buildEmpty()
              : GestureDetector(
                  onPanDown: _onPanDown,
                  onPanEnd: _onPanEnd,
                  child: PageView.builder(
                    controller: _pageCtrl,
                    clipBehavior: Clip.none,
                    physics: const BouncingScrollPhysics(),
                    itemBuilder: (_, index) {
                      final item = _items[index % _items.length];
                      final isActive = (index % _items.length) == _dotIndex;
                      return AnimatedScale(
                        scale: isActive ? 1.0 : 0.95,
                        duration: const Duration(milliseconds: 300),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 5),
                          child: GestureDetector(
                            onTap: () async {
                              if (item.sourceUrl.isEmpty) return;
                              final uri = Uri.tryParse(item.sourceUrl);
                              if (uri != null && await canLaunchUrl(uri)) {
                                await launchUrl(
                                  uri,
                                  mode: LaunchMode.externalApplication,
                                );
                              }
                            },
                            child: _NewsCard(item: item),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),

        // ── Dot indicators ────────────────────────────────────────────────
        if (!_loading && _items.length > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_items.length, (i) {
              final active = i == _dotIndex;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 16 : 6,
                height: 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: active
                      ? const Color(0xFF000000)
                      : const Color(0xFF2A3350),
                  boxShadow: active
                      ? [
                          BoxShadow(
                            color: const Color(
                              0xFF000000,
                            ).withValues(alpha: 0.5),
                            blurRadius: 4,
                          ),
                        ]
                      : null,
                ),
              );
            }),
          ),
        ],
      ],
    );
  }

  // ── State widgets ─────────────────────────────────────────────────────────

  Widget _buildShimmer() {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      physics: const NeverScrollableScrollPhysics(),
      itemCount: 3,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (_, _) =>
          _ShimmerCard(width: MediaQuery.of(context).size.width * 0.78),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.wifi_off_rounded, color: Colors.white24, size: 28),
          const SizedBox(height: 8),
          const Text(
            'Could not load tourism news',
            style: TextStyle(color: Colors.white38, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return const Center(
      child: Text(
        'No news available',
        style: TextStyle(color: Colors.white38, fontSize: 12),
      ),
    );
  }
}

// ── News card ─────────────────────────────────────────────────────────────────

class _NewsCard extends StatelessWidget {
  final _NewsItem item;
  const _NewsCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF141115),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFF2A3350).withValues(alpha: 0.6),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.30),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Image ─────────────────────────────────────────────────
            Expanded(
              flex: 5,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(18),
                ),
                child: _NewsImage(url: item.imageUrl),
              ),
            ),

            // ── Text content ──────────────────────────────────────────
            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Date badge
                    if (item.date.isNotEmpty)
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            color: Color(0xFF33A1FD),
                            size: 10,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            item.date,
                            style: const TextStyle(
                              color: Color(0xFF33A1FD),
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.2,
                            ),
                          ),
                        ],
                      ),

                    const SizedBox(height: 4),

                    // Title
                    Flexible(
                      child: Text(
                        item.title,
                        style: const TextStyle(
                          color: Color(0xFFFDFFFC),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),

                    // Summary
                    if (item.summary.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        item.summary,
                        style: const TextStyle(
                          color: Color(0xFF888888),
                          fontSize: 10,
                          height: 1.4,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Image with network loading + fallback ─────────────────────────────────────

class _NewsImage extends StatelessWidget {
  final String url;
  const _NewsImage({required this.url});

  @override
  Widget build(BuildContext context) {
    if (url.isEmpty) return const _ImagePlaceholder();

    // URL-encode spaces that SLTDA image filenames occasionally contain.
    final encoded = Uri.encodeFull(url);

    return Image.network(
      encoded,
      width: double.infinity,
      height: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => const _ImagePlaceholder(),
      loadingBuilder: (_, child, progress) {
        if (progress == null) return child;
        return const _ImagePlaceholder();
      },
    );
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF1E2535),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.newspaper_outlined,
              color: const Color(0xFF000000).withValues(alpha: 0.30),
              size: 28,
            ),
            const SizedBox(height: 4),
            Text(
              'SLTDA',
              style: TextStyle(
                color: const Color(0xFF000000).withValues(alpha: 0.30),
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Shimmer loading card ──────────────────────────────────────────────────────

class _ShimmerCard extends StatefulWidget {
  final double width;
  const _ShimmerCard({required this.width});

  @override
  State<_ShimmerCard> createState() => _ShimmerCardState();
}

class _ShimmerCardState extends State<_ShimmerCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _anim = Tween<double>(
      begin: 0.3,
      end: 0.7,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, _) => Container(
        width: widget.width,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(
                const Color(0xFF1E2535),
                const Color(0xFF2A3550),
                _anim.value,
              )!,
              Color.lerp(
                const Color(0xFF151D2E),
                const Color(0xFF1E2B40),
                _anim.value,
              )!,
            ],
          ),
          border: Border.all(
            color: const Color(0xFF2A3350).withValues(alpha: 0.5),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image placeholder
            Expanded(
              flex: 5,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(18),
                ),
                child: Container(color: const Color(0xFF1A2235)),
              ),
            ),
            // Text placeholders
            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 8,
                      width: 80,
                      decoration: BoxDecoration(
                        color: const Color(0xFF2A3350),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      height: 10,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0xFF2A3350),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: 10,
                      width: widget.width * 0.65,
                      decoration: BoxDecoration(
                        color: const Color(0xFF2A3350),
                        borderRadius: BorderRadius.circular(4),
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
}
