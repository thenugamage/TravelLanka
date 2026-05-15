import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../widgets/itinerary_card.dart';

// ── Data model ────────────────────────────────────────────────────────────────

enum _Role { user, bot }

class _Message {
  final _Role role;
  final String text;
  final Map<String, dynamic>? itinerary;
  final bool isReplan;
  final double? costDelta;

  const _Message({
    required this.role,
    required this.text,
    this.itinerary,
    this.isReplan = false,
    this.costDelta,
  });

  Map<String, dynamic> toHistory() => {
        'role': role == _Role.user ? 'user' : 'assistant',
        'content': text,
      };

  Map<String, dynamic> toJson() => {
        'role': role == _Role.user ? 'user' : 'bot',
        'text': text,
        'itinerary': itinerary,
        'isReplan': isReplan,
        'costDelta': costDelta,
      };

  factory _Message.fromJson(Map<String, dynamic> j) => _Message(
        role: j['role'] == 'user' ? _Role.user : _Role.bot,
        text: j['text'] as String? ?? '',
        itinerary: j['itinerary'] as Map<String, dynamic>?,
        isReplan: j['isReplan'] as bool? ?? false,
        costDelta: (j['costDelta'] as num?)?.toDouble(),
      );
}

// ── Screen ────────────────────────────────────────────────────────────────────

class ChatScreen extends StatefulWidget {
  final Map<String, dynamic>? initialItinerary;
  final Map<String, dynamic>? initialUserProfile;
  final String? initialWelcomeMessage;

  const ChatScreen({
    super.key,
    this.initialItinerary,
    this.initialUserProfile,
    this.initialWelcomeMessage,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen>
    with TickerProviderStateMixin {
  final _messages = <_Message>[];
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();
  bool _isLoading = false;
  bool _isSaving = false;
  bool _isInjectingLocation = false;
  Map<String, dynamic>? _currentItinerary;
  Map<String, dynamic>? _userProfile;
  String _userName = 'Traveller';
  bool _isRestoring = true;
  bool _isCompleting = false;
  Timer? _autoSaveTimer;

  late AnimationController _dotController;

  @override
  void initState() {
    super.initState();
    _dotController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    _initSession();
  }

  Future<void> _initSession() async {
    final name = await AuthService.getUserName();
    final firstName = name.split(' ').first;
    if (!mounted) return;
    setState(() => _userName = firstName);

    if (widget.initialItinerary != null) {
      _currentItinerary = widget.initialItinerary;
      _userProfile = widget.initialUserProfile;
      setState(() => _isRestoring = false);
      _addBotMessage(
        widget.initialWelcomeMessage ??
            "Hi $_userName! 🎉 I've generated your personalized Sri Lanka itinerary.\n\n"
            "Feel free to ask me to customize anything — change destinations, adjust budget, "
            "modify hotels, or add activities!",
        itinerary: _currentItinerary,
      );
      _scheduleAutoSave();
      return;
    }

    try {
      final token = await AuthService.getToken();
      if (token != null && token.isNotEmpty) {
        final session = await ApiService.getActiveTrip(token: token);
        if (session != null && mounted) {
          _currentItinerary = session['itinerary'] as Map<String, dynamic>?;
          _userProfile = session['user_profile'] as Map<String, dynamic>?;
          final rawHistory = session['chat_history'] as List?;
          if (rawHistory != null && rawHistory.isNotEmpty) {
            final restored = rawHistory
                .map((e) => _Message.fromJson(e as Map<String, dynamic>))
                .toList();
            setState(() {
              _messages.addAll(restored);
              _isRestoring = false;
            });
            _scrollToBottom();
            return;
          }
          // Session exists with itinerary but no chat history — show welcome back
          if (_currentItinerary != null) {
            setState(() => _isRestoring = false);
            _addBotMessage(
              "Welcome back, $_userName! 👋 Your trip is still active.\n\n"
              "Here's your itinerary — feel free to ask me to adjust anything!",
              itinerary: _currentItinerary,
            );
            return;
          }
        }
      }
    } catch (_) {
      // Fall through to fresh start
    }

    if (mounted) {
      setState(() => _isRestoring = false);
      _addBotMessage(
        "Hi $_userName! I'm your AI Travel Planner for Sri Lanka.\n\n"
        "Are you visiting Sri Lanka as a tourist, or are you a local planning a trip within Sri Lanka?",
      );
    }
  }

  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(seconds: 2), _autoSave);
  }

  Future<void> _autoSave() async {
    if (_currentItinerary == null) return;
    try {
      final token = await AuthService.getToken();
      if (token == null || token.isEmpty) return;
      await ApiService.saveActiveTrip(
        data: {
          'itinerary': _currentItinerary,
          'user_profile': _userProfile,
          'chat_history': _messages.map((m) => m.toJson()).toList(),
        },
        token: token,
      );
    } catch (_) {
      // Silent — auto-save is best-effort
    }
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    _dotController.dispose();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _addBotMessage(
    String text, {
    Map<String, dynamic>? itinerary,
    bool isReplan = false,
    double? costDelta,
  }) {
    setState(() {
      _messages.add(_Message(
        role: _Role.bot,
        text: text,
        itinerary: itinerary,
        isReplan: isReplan,
        costDelta: costDelta,
      ));
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    final text = _inputController.text.trim();
    if (text.isEmpty || _isLoading) return;

    _inputController.clear();
    setState(() {
      _messages.add(_Message(role: _Role.user, text: text));
      _isLoading = true;
    });
    _scrollToBottom();

    try {
      final history = _messages
          .where((m) => m.role == _Role.user || m.itinerary == null)
          .map((m) => m.toHistory())
          .toList();

      final response = await ApiService.sendChatMessage(
        message: text,
        history: history,
        currentItinerary: _currentItinerary,
        userProfile: _userProfile,
      );

      final reply = response['reply'] as String? ?? '';
      final updated = response['updated'] as bool? ?? false;
      Map<String, dynamic>? itinerary;
      bool isReplan = false;
      double? costDelta;

      if (response['user_profile'] != null) {
        _userProfile = response['user_profile'] as Map<String, dynamic>;
      }

      if (updated && response['itinerary'] != null) {
        itinerary = response['itinerary'] as Map<String, dynamic>;
        if (_currentItinerary != null) {
          isReplan = true;
          final oldCost = (_currentItinerary!['total_cost_lkr'] as num?)?.toDouble() ?? 0;
          final newCost = (itinerary['total_cost_lkr'] as num?)?.toDouble() ?? 0;
          costDelta = newCost - oldCost;
        }
        _currentItinerary = itinerary;
      }

      if (mounted) {
        setState(() => _isLoading = false);
        _addBotMessage(reply, itinerary: itinerary, isReplan: isReplan, costDelta: costDelta);
        // Always persist after every exchange — covers plain-text messages too
        if (_currentItinerary != null) _scheduleAutoSave();
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _addBotMessage('Sorry, something went wrong: ${e.message}');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        final msg = e.toString().toLowerCase().contains('timeout')
            ? 'The server is taking longer than usual. Please try again.'
            : 'Connection error. Please check your network and try again.';
        _addBotMessage(msg);
      }
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1320),
      appBar: _buildAppBar(),
      body: Column(
        children: [
          Expanded(child: _buildMessageList()),
          _buildSuggestionChips(),
          _buildInputBar(),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final hasItinerary = _currentItinerary != null;
    return AppBar(
      backgroundColor: const Color(0xFF141115),
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new,
            color: Color(0xFF33A1FD), size: 18),
        onPressed: () => Navigator.pop(context),
      ),
      title: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFF2176FF), Color(0xFF33A1FD)],
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF2176FF).withValues(alpha: 0.4),
                  blurRadius: 8,
                ),
              ],
            ),
            child: const Icon(Icons.smart_toy_outlined,
                color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'AI Travel Planner',
                style: TextStyle(
                  color: Color(0xFFFDFFFC),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                hasItinerary ? 'Trip in progress' : 'Ready to plan',
                style: TextStyle(
                  color: hasItinerary
                      ? const Color(0xFF40C9A2)
                      : const Color(0xFF888888),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        if (hasItinerary) ...[
          _isCompleting
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF40C9A2),
                    ),
                  ),
                )
              : IconButton(
                  icon: const Icon(Icons.check_circle_outline,
                      color: Color(0xFF40C9A2), size: 22),
                  tooltip: 'Mark trip as completed',
                  onPressed: _confirmCompleteTrip,
                ),
          _isSaving
              ? const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFF40C9A2),
                    ),
                  ),
                )
              : IconButton(
                  icon: const Icon(Icons.bookmark_add_outlined,
                      color: Color(0xFF40C9A2), size: 22),
                  tooltip: 'Save trip',
                  onPressed: _saveTrip,
                ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Color(0xFF33A1FD), size: 20),
            tooltip: 'Reset conversation',
            onPressed: _confirmReset,
          ),
        ],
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

  Future<void> _saveTrip() async {
    final itinerary = _currentItinerary;
    if (itinerary == null || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final token = await AuthService.getToken();
      final profile = _userProfile ?? {};
      final days = itinerary['days'] as List? ?? [];
      final params = {
        'days': (profile['days'] as num?)?.toInt() ?? days.length,
        'budget_lkr': (profile['budget_lkr'] as num?)?.toDouble() ?? 0,
        'group_size': (profile['group_size'] as num?)?.toInt() ?? 1,
        'interests': profile['interests'] ?? [],
        'start_location': profile['start_location'] ?? '',
        'total_cost_lkr': itinerary['total_cost_lkr'] ?? 0,
        'remaining_budget_lkr': itinerary['remaining_budget_lkr'] ?? 0,
        'cost_breakdown': itinerary['cost_breakdown'] ?? {},
        'legs': itinerary['legs'] ?? [],
        'days_plan': days,
        'feedback': itinerary['feedback'],
      };
      await ApiService.saveCurrentItinerary(params, token: token);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Trip saved successfully!'),
            backgroundColor: Color(0xFF40C9A2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Save failed: ${e.message}'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Save failed: connection error.'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _confirmCompleteTrip() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A2035),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Mark trip as completed?',
            style: TextStyle(color: Color(0xFFFDFFFC), fontSize: 16)),
        content: const Text(
          'This will end the current trip session. The itinerary will no longer be restored when you reopen the chat.',
          style: TextStyle(color: Color(0xFFCCCCCC), fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel',
                style: TextStyle(color: Color(0xFF888888))),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _completeTrip();
            },
            child: const Text('Complete Trip',
                style: TextStyle(color: Color(0xFF40C9A2))),
          ),
        ],
      ),
    );
  }

  Future<void> _completeTrip() async {
    setState(() => _isCompleting = true);
    try {
      final token = await AuthService.getToken();
      if (token != null && token.isNotEmpty) {
        await ApiService.clearActiveTrip(token: token);
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _isCompleting = false;
      _messages.clear();
      _currentItinerary = null;
      _userProfile = null;
    });
    _addBotMessage(
      "Great! I hope you had an amazing trip, $_userName! 🌟\n\n"
      "Whenever you're ready to plan your next adventure, I'm here to help!",
    );
  }

  void _confirmReset() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A2035),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Reset conversation?',
            style: TextStyle(color: Color(0xFFFDFFFC), fontSize: 16)),
        content: const Text(
          'This will clear the current itinerary and start fresh.',
          style: TextStyle(color: Color(0xFFCCCCCC), fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel',
                style: TextStyle(color: Color(0xFF888888))),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                final token = await AuthService.getToken();
                if (token != null && token.isNotEmpty) {
                  await ApiService.clearActiveTrip(token: token);
                }
              } catch (_) {}
              if (!mounted) return;
              setState(() {
                _messages.clear();
                _currentItinerary = null;
                _userProfile = null;
              });
              _addBotMessage(
                "Fresh start, $_userName! Are you visiting Sri Lanka as a tourist, "
                "or are you a local planning a trip within Sri Lanka?",
              );
            },
            child: const Text('Reset',
                style: TextStyle(color: Color(0xFF40C9A2))),
          ),
        ],
      ),
    );
  }

  // ── Message list ──────────────────────────────────────────────────────────

  Widget _buildMessageList() {
    if (_isRestoring) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Color(0xFF33A1FD)),
            SizedBox(height: 12),
            Text(
              'Restoring your trip...',
              style: TextStyle(color: Color(0xFF888888), fontSize: 13),
            ),
          ],
        ),
      );
    }
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      itemCount: _messages.length + (_isLoading ? 1 : 0),
      itemBuilder: (_, i) {
        if (i == _messages.length) return _buildTypingIndicator();
        return _buildMessageItem(_messages[i]);
      },
    );
  }

  Widget _buildBotAvatar() {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [Color(0xFF2176FF), Color(0xFF33A1FD)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2176FF).withValues(alpha: 0.30),
            blurRadius: 6,
          ),
        ],
      ),
      child: const Icon(Icons.auto_awesome, color: Colors.white, size: 14),
    );
  }

  Widget _buildMessageItem(_Message msg) {
    final isUser = msg.role == _Role.user;
    return Padding(
      padding: EdgeInsets.only(
        top: 6,
        bottom: msg.itinerary != null ? 2 : 6,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Bubble row — constrained to 75% so chat bubbles don't sprawl
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isUser) ...[
                _buildBotAvatar(),
                const SizedBox(width: 8),
              ],
              if (isUser) const Spacer(),
              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.75,
                  ),
                  child: _buildBubble(msg.text, isUser),
                ),
              ),
              if (!isUser) const SizedBox(width: 40),
            ],
          ),
          // Itinerary card — full column width, outside the 75% constraint
          if (msg.itinerary != null) ...[
            const SizedBox(height: 8),
            ItineraryCard(
              data: msg.itinerary!,
              isReplan: msg.isReplan,
              costDelta: msg.costDelta,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBubble(String text, bool isUser) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        gradient: isUser
            ? const LinearGradient(
                colors: [Color(0xFF2176FF), Color(0xFF33A1FD)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: isUser ? null : const Color(0xFF1A2035),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(20),
          topRight: const Radius.circular(20),
          bottomLeft: Radius.circular(isUser ? 20 : 4),
          bottomRight: Radius.circular(isUser ? 4 : 20),
        ),
        border: isUser
            ? Border.all(color: Colors.white.withValues(alpha: 0.15))
            : Border.all(
                color: const Color(0xFF2176FF).withValues(alpha: 0.28),
                width: 1,
              ),
        boxShadow: [
          BoxShadow(
            color: isUser
                ? const Color(0xFF2176FF).withValues(alpha: 0.25)
                : Colors.black.withValues(alpha: 0.15),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        text,
        style: TextStyle(
          color: isUser ? Colors.white : const Color(0xFFE8E8E8),
          fontSize: 13.5,
          height: 1.55,
          letterSpacing: 0.1,
        ),
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildBotAvatar(),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xFF1A2035),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
                bottomRight: Radius.circular(20),
                bottomLeft: Radius.circular(4),
              ),
              border: Border.all(
                color: const Color(0xFF2176FF).withValues(alpha: 0.28),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ...List.generate(3, (i) => _buildDot(i)),
                const SizedBox(width: 10),
                const Text(
                  'AI is thinking…',
                  style: TextStyle(
                    color: Color(0xFF666688),
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDot(int index) {
    return AnimatedBuilder(
      animation: _dotController,
      builder: (_, _) {
        final phase = (_dotController.value + index / 3) % 1.0;
        final scale = phase < 0.5
            ? 0.6 + 0.4 * (phase * 2)
            : 0.6 + 0.4 * ((1 - phase) * 2);
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: 8 * scale,
          height: 8 * scale,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF33A1FD).withValues(alpha: 0.8),
          ),
        );
      },
    );
  }

  // ── Suggestion chips ──────────────────────────────────────────────────────

  List<String> get _suggestions {
    if (_currentItinerary != null) {
      return [
        'Change to budget hotels',
        'Change to luxury hotels',
        'Add more nature activities',
        'Add more beach activities',
        'Increase my budget',
        'Make it shorter',
        'Include return journey',
      ];
    }

    final lastBotText = _messages
        .lastWhere((m) => m.role == _Role.bot,
            orElse: () => const _Message(role: _Role.bot, text: ''))
        .text
        .toLowerCase();

    if (lastBotText.contains('tourist') ||
        lastBotText.contains('local') ||
        lastBotText.contains('visiting')) {
      return ['I am a tourist visiting Sri Lanka', 'I am a local traveller'];
    }
    if (lastBotText.contains('starting') ||
        lastBotText.contains('from') ||
        lastBotText.contains('where') && lastBotText.contains('location')) {
      return ['Colombo', 'Kandy', 'Galle', 'Negombo', 'Jaffna', 'Ella'];
    }
    if (lastBotText.contains('budget')) {
      return [
        'Around LKR 20,000',
        'Around LKR 50,000',
        'Around LKR 100,000',
        'Around LKR 200,000',
      ];
    }
    if (lastBotText.contains('day') ||
        lastBotText.contains('long') ||
        lastBotText.contains('duration')) {
      return ['3 days', '5 days', '7 days', '10 days', '2 weeks'];
    }
    if (lastBotText.contains('interest') ||
        lastBotText.contains('activ') ||
        lastBotText.contains('enjoy')) {
      return [
        'Beaches & surfing',
        'Wildlife & nature',
        'History & culture',
        'Adventure sports',
        'Food & city life',
      ];
    }
    if (lastBotText.contains('hotel') ||
        lastBotText.contains('accommodation') ||
        lastBotText.contains('stay')) {
      return ['Budget guesthouse', 'Mid-range hotel', 'Luxury resort'];
    }
    if (lastBotText.contains('group') || lastBotText.contains('travel') && lastBotText.contains('with')) {
      return ['Just me', '2 people', 'Family of 4', 'Group of 6+'];
    }

    // Default early-conversation chips
    return ['I am a tourist visiting Sri Lanka', 'I am a local traveller'];
  }

  Widget _buildSuggestionChips() {
    final chips = _suggestions;
    if (chips.isEmpty || _isLoading) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
          child: Row(
            children: [
              const Icon(Icons.lightbulb_outline, color: Color(0xFF555577), size: 12),
              const SizedBox(width: 4),
              const Text(
                'Quick replies',
                style: TextStyle(color: Color(0xFF555577), fontSize: 10, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 36,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
            itemCount: chips.length,
            itemBuilder: (_, i) {
              return GestureDetector(
                onTap: () {
                  _inputController.text = chips[i];
                  _sendMessage();
                },
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2176FF).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFF2176FF).withValues(alpha: 0.40),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF2176FF).withValues(alpha: 0.08),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                  child: Text(
                    chips[i],
                    style: const TextStyle(
                      color: Color(0xFF66B5FF),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _injectLocation() async {
    if (_isInjectingLocation) return;
    setState(() => _isInjectingLocation = true);

    final loc = await LocationService.instance.getCurrentLocation();
    if (!mounted) return;

    if (!loc.hasLocation) {
      setState(() => _isInjectingLocation = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(loc.error ?? 'Could not get location.'),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ));
      return;
    }

    // Try to identify the specific venue the user is physically at.
    // Falls back to the generic "near <city>" context on any error.
    String locationText;
    try {
      final venue = await ApiService.getVenueHere(
        lat: loc.position!.latitude,
        lng: loc.position!.longitude,
      );
      if (venue != null) {
        final name = venue['name'] as String;
        final type = venue['type'] as String?;
        locationText = type != null
            ? 'I am currently at $name (a $type) near ${loc.nearestPlace ?? "my location"}'
            : 'I am currently at $name';
      } else {
        locationText = loc.chatContext;
      }
    } catch (_) {
      locationText = loc.chatContext;
    }

    if (!mounted) return;
    setState(() => _isInjectingLocation = false);

    final existing = _inputController.text.trim();
    _inputController.text =
        existing.isEmpty ? '$locationText ' : '$locationText $existing';
    _inputController.selection = TextSelection.fromPosition(
        TextPosition(offset: _inputController.text.length));
  }

  // ── Input bar ─────────────────────────────────────────────────────────────

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
      decoration: BoxDecoration(
        color: const Color(0xFF0E1320),
        border: Border(
          top: BorderSide(
            color: const Color(0xFF2176FF).withValues(alpha: 0.18),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          _buildLocationButton(),
          const SizedBox(width: 8),
          Expanded(child: _buildInputField()),
          const SizedBox(width: 10),
          _buildSendButton(),
        ],
      ),
    );
  }

  Widget _buildLocationButton() {
    return GestureDetector(
      onTap: _isInjectingLocation ? null : _injectLocation,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: _isInjectingLocation
              ? const Color(0xFF40C9A2).withValues(alpha: 0.08)
              : const Color(0xFF1A2035),
          border: Border.all(
            color: _isInjectingLocation
                ? const Color(0xFF40C9A2).withValues(alpha: 0.5)
                : const Color(0xFF2176FF).withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _isInjectingLocation
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                        color: Color(0xFF40C9A2), strokeWidth: 2),
                  )
                : const Icon(Icons.my_location,
                    color: Color(0xFF40C9A2), size: 14),
            const SizedBox(width: 5),
            Text(
              _isInjectingLocation ? 'Getting…' : 'My Location',
              style: const TextStyle(
                color: Color(0xFF40C9A2),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: TextField(
          controller: _inputController,
          style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 14),
          maxLines: 4,
          minLines: 1,
          textInputAction: TextInputAction.send,
          onSubmitted: (_) => _sendMessage(),
          decoration: InputDecoration(
            hintText: 'Ask me about your Sri Lanka trip…',
            hintStyle: const TextStyle(
              color: Color(0xFF888888),
              fontSize: 13,
            ),
            filled: true,
            fillColor: const Color(0xFF1A2035).withValues(alpha: 0.9),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: BorderSide(
                color: const Color(0xFF2176FF).withValues(alpha: 0.3),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: const BorderSide(
                color: Color(0xFF33A1FD),
                width: 1.2,
              ),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          ),
        ),
      ),
    );
  }

  Widget _buildSendButton() {
    return GestureDetector(
      onTap: _sendMessage,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: _isLoading
              ? LinearGradient(
                  colors: [
                    const Color(0xFF40C9A2).withValues(alpha: 0.4),
                    const Color(0xFF40C9A2).withValues(alpha: 0.4),
                  ],
                )
              : const LinearGradient(
                  colors: [Color(0xFF40C9A2), Color(0xFFA3F7B5)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          boxShadow: _isLoading
              ? []
              : [
                  BoxShadow(
                    color: const Color(0xFF40C9A2).withValues(alpha: 0.4),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
        ),
        child: Icon(
          _isLoading ? Icons.hourglass_top_rounded : Icons.send_rounded,
          color: _isLoading ? const Color(0xFF888888) : const Color(0xFF141115),
          size: 20,
        ),
      ),
    );
  }
}
