import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../theme/destination_theme.dart';
import 'package:intl/intl.dart';

class ItineraryHistoryScreen extends StatefulWidget {
  const ItineraryHistoryScreen({super.key});

  @override
  State<ItineraryHistoryScreen> createState() => _ItineraryHistoryScreenState();
}

class _ItineraryHistoryScreenState extends State<ItineraryHistoryScreen> {
  List<Map<String, dynamic>> _itineraries = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadItineraries();
  }

  Future<void> _loadItineraries() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final apiService = context.read<ApiService>();
      final itineraries = await apiService.getItineraries();

      setState(() {
        _itineraries = itineraries.cast<Map<String, dynamic>>();
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  String _getDominantCategory(Map<String, dynamic> itinerary) {
    final days = itinerary['days'] as List?;
    if (days == null || days.isEmpty) return 'default';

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

    if (categoryCounts.isEmpty) return 'default';

    final sorted = categoryCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return sorted.first.key;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Trip History'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadItineraries,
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
                        onPressed: _loadItineraries,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : _itineraries.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.history,
                              size: 64, color: Colors.grey[300]),
                          const SizedBox(height: 16),
                          Text(
                            'No saved itineraries',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Your past trips will appear here',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadItineraries,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _itineraries.length,
                        itemBuilder: (context, index) {
                          final itinerary = _itineraries[index];
                          final category = _getDominantCategory(itinerary);
                          final accentColor =
                              DestinationTheme.accentColorForCategory(category);

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(
                                color: accentColor.withOpacity(0.3),
                                width: 2,
                              ),
                            ),
                            child: ListTile(
                              contentPadding: const EdgeInsets.all(16),
                              leading: Container(
                                width: 48,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: accentColor.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(Icons.map, color: accentColor),
                              ),
                              title: Text(
                                itinerary['title'] ?? 'Untitled Trip',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(Icons.calendar_today,
                                          size: 14, color: Colors.grey[600]),
                                      const SizedBox(width: 4),
                                      Text('${itinerary['total_days']} days'),
                                      const SizedBox(width: 12),
                                      Icon(Icons.attach_money,
                                          size: 14, color: Colors.grey[600]),
                                      const SizedBox(width: 4),
                                      Text(
                                          'LKR ${NumberFormat('#,###').format(itinerary['total_cost'])}'),
                                    ],
                                  ),
                                  if (itinerary['created_at'] != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'Created: ${_formatDate(itinerary['created_at'])}',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey[600]),
                                    ),
                                  ],
                                ],
                              ),
                              trailing: PopupMenuButton<String>(
                                onSelected: (value) {
                                  if (value == 'view') {
                                    _viewItinerary(itinerary);
                                  } else if (value == 'duplicate') {
                                    _duplicateItinerary(itinerary);
                                  }
                                },
                                itemBuilder: (context) => [
                                  const PopupMenuItem(
                                    value: 'view',
                                    child: Row(
                                      children: [
                                        Icon(Icons.visibility),
                                        SizedBox(width: 8),
                                        Text('View'),
                                      ],
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'duplicate',
                                    child: Row(
                                      children: [
                                        Icon(Icons.copy),
                                        SizedBox(width: 8),
                                        Text('Duplicate'),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }

  void _viewItinerary(Map<String, dynamic> itinerary) {
    final category = _getDominantCategory(itinerary);
    final theme = DestinationTheme.themeForCategory(category);
    final accentColor = DestinationTheme.accentColorForCategory(category);

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => Theme(
          data: theme,
          child: _ItineraryDetailScreen(
            itinerary: itinerary,
            accentColor: accentColor,
          ),
        ),
      ),
    );
  }

  void _duplicateItinerary(Map<String, dynamic> itinerary) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Duplicate Itinerary'),
        content: const Text(
          'This will create a copy of this itinerary. Note: Backend duplicate endpoint not yet implemented, so this is a placeholder feature.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Duplicate functionality coming soon!'),
                ),
              );
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  String _formatDate(String? dateStr) {
    if (dateStr == null) return '';
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('MMM dd, yyyy').format(date);
    } catch (e) {
      return dateStr;
    }
  }
}

class _ItineraryDetailScreen extends StatelessWidget {
  final Map<String, dynamic> itinerary;
  final Color accentColor;

  const _ItineraryDetailScreen({
    required this.itinerary,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(itinerary['title'] ?? 'Itinerary'),
      ),
      body: ListView(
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
                    itinerary['title'] ?? 'Your Trip',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: accentColor,
                        ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(
                        avatar: const Icon(Icons.calendar_today, size: 16),
                        label: Text('${itinerary['total_days']} days'),
                        backgroundColor: accentColor.withOpacity(0.1),
                      ),
                      Chip(
                        avatar: const Icon(Icons.attach_money, size: 16),
                        label: Text(
                            'LKR ${NumberFormat('#,###').format(itinerary['total_cost'])}'),
                        backgroundColor: accentColor.withOpacity(0.1),
                      ),
                      if (itinerary['within_budget'] == true)
                        const Chip(
                          avatar: Icon(Icons.check_circle, size: 16),
                          label: Text('Within budget'),
                          backgroundColor: Colors.green,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Days (simplified view)
          ...(itinerary['days'] as List).map((day) {
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Day ${day['day']}',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 8),
                    if (day['destinations'] != null)
                      ...(day['destinations'] as List).map((dest) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Icon(Icons.place, size: 16, color: accentColor),
                              const SizedBox(width: 8),
                              Expanded(child: Text(dest['name'] ?? '')),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}
