import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../theme/destination_theme.dart';
import 'package:intl/intl.dart';

class ItineraryScreen extends StatefulWidget {
  const ItineraryScreen({super.key});

  @override
  State<ItineraryScreen> createState() => _ItineraryScreenState();
}

class _ItineraryScreenState extends State<ItineraryScreen> {
  Map<String, dynamic>? _itinerary;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadLatestItinerary();
  }

  Future<void> _loadLatestItinerary() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final apiService = context.read<ApiService>();
      final itineraries = await apiService.getItineraries();

      setState(() {
        if (itineraries.isNotEmpty) {
          // Get the most recent itinerary
          _itinerary = itineraries.first;
        }
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  String _getDominantCategory() {
    if (_itinerary == null) return 'default';

    // Try to determine dominant category from itinerary days
    final days = _itinerary!['days'] as List?;
    if (days == null || days.isEmpty) return 'default';

    // Count categories
    final categoryCounts = <String, int>{};
    for (final day in days) {
      final destinations = day['destinations'] as List?;
      if (destinations != null) {
        for (final dest in destinations) {
          final category = dest['category'] as String?;
          if (category != null) {
            categoryCounts[category] = (categoryCounts[category] ?? 0) + 1;
          }
        }
      }
    }

    // Return most common category
    if (categoryCounts.isEmpty) return 'default';

    final sorted = categoryCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return sorted.first.key;
  }

  @override
  Widget build(BuildContext context) {
    final dominantCategory = _getDominantCategory();
    final theme = DestinationTheme.themeForCategory(dominantCategory);
    final accentColor =
        DestinationTheme.accentColorForCategory(dominantCategory);

    return Theme(
      data: theme,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Your Itinerary'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loadLatestItinerary,
            ),
          ],
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _errorMessage != null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline,
                            size: 48, color: Colors.red[300]),
                        const SizedBox(height: 16),
                        Text('Error: $_errorMessage'),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _loadLatestItinerary,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : _itinerary == null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.map_outlined,
                                size: 64, color: Colors.grey[300]),
                            const SizedBox(height: 16),
                            Text(
                              'No itinerary yet',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Start a conversation to plan your trip!',
                              style: TextStyle(color: Colors.grey[600]),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadLatestItinerary,
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            // Title Card
                            Card(
                              color: accentColor.withOpacity(0.1),
                              child: Padding(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _itinerary!['title'] ??
                                          'Your Sri Lanka Adventure',
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                            color: accentColor,
                                          ),
                                    ),
                                    const SizedBox(height: 16),
                                    Row(
                                      children: [
                                        _InfoChip(
                                          icon: Icons.calendar_today,
                                          label:
                                              '${_itinerary!['total_days']} days',
                                          color: accentColor,
                                        ),
                                        const SizedBox(width: 8),
                                        _InfoChip(
                                          icon: Icons.attach_money,
                                          label:
                                              'LKR ${_formatNumber(_itinerary!['total_cost'])}',
                                          color: accentColor,
                                        ),
                                        const SizedBox(width: 8),
                                        if (_itinerary!['within_budget'] ==
                                            true)
                                          const _InfoChip(
                                            icon: Icons.check_circle,
                                            label: 'Within budget',
                                            color: Colors.green,
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),

                            // Days
                            ...(_itinerary!['days'] as List).map((day) {
                              return _DayCard(
                                day: day,
                                accentColor: accentColor,
                              );
                            }),

                            const SizedBox(height: 16),

                            // Summary
                            if (_itinerary!['summary'] != null)
                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(Icons.summarize,
                                              color: accentColor),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Trip Summary',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium
                                                ?.copyWith(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      ..._buildSummary(_itinerary!['summary']),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
      ),
    );
  }

  List<Widget> _buildSummary(Map<String, dynamic> summary) {
    return [
      _SummaryRow('Total Destinations',
          summary['total_destinations']?.toString() ?? '0'),
      _SummaryRow('Accommodation',
          'LKR ${_formatNumber(summary['accommodation_cost'])}'),
      _SummaryRow(
          'Transport', 'LKR ${_formatNumber(summary['transport_cost'])}'),
      _SummaryRow('Meals', 'LKR ${_formatNumber(summary['meals_cost'])}'),
      _SummaryRow(
          'Activities', 'LKR ${_formatNumber(summary['activities_cost'])}'),
    ];
  }

  String _formatNumber(dynamic value) {
    if (value == null) return '0';
    final formatter = NumberFormat('#,###');
    return formatter.format(value);
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _InfoChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _DayCard extends StatefulWidget {
  final Map<String, dynamic> day;
  final Color accentColor;

  const _DayCard({
    required this.day,
    required this.accentColor,
  });

  @override
  State<_DayCard> createState() => _DayCardState();
}

class _DayCardState extends State<_DayCard> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final destinations = widget.day['destinations'] as List?;
    final transport = widget.day['transport'] as List?;
    final accommodation = widget.day['accommodation'] as Map?;
    final dailyTotal = widget.day['daily_total'];

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: widget.accentColor.withOpacity(0.3), width: 2),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () {
              setState(() {
                _isExpanded = !_isExpanded;
              });
            },
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: widget.accentColor,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        '${widget.day['day']}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Day ${widget.day['day']}',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                        if (destinations != null && destinations.isNotEmpty)
                          Text(
                            destinations.map((d) => d['name']).join(' • '),
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: Colors.grey[600],
                                    ),
                          ),
                      ],
                    ),
                  ),
                  if (dailyTotal != null)
                    Text(
                      'LKR ${NumberFormat('#,###').format(dailyTotal)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: widget.accentColor,
                      ),
                    ),
                  const SizedBox(width: 8),
                  Icon(
                    _isExpanded ? Icons.expand_less : Icons.expand_more,
                    color: widget.accentColor,
                  ),
                ],
              ),
            ),
          ),
          if (_isExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(),

                  // Transport
                  if (transport != null && transport.isNotEmpty)
                    ...transport.map((t) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            children: [
                              Icon(Icons.directions_bus,
                                  size: 20, color: Colors.grey[600]),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${t['from']} → ${t['to']}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w500),
                                    ),
                                    Text(
                                      '${t['mode']} • ${t['duration_minutes']} min • LKR ${t['cost']}',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600]),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )),

                  // Destinations
                  if (destinations != null)
                    ...destinations.map((dest) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.place,
                                  size: 20, color: widget.accentColor),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      dest['name'] ?? '',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w500),
                                    ),
                                    if (dest['description'] != null)
                                      Text(
                                        dest['description'],
                                        style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey[600]),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )),

                  // Accommodation
                  if (accommodation != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          Icon(Icons.hotel, size: 20, color: Colors.grey[600]),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${accommodation['level']} accommodation in ${accommodation['location']} • LKR ${accommodation['cost']}',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey[700])),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}
