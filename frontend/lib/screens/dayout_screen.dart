import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../widgets/dayout_plan_card.dart';

// ── Data model ────────────────────────────────────────────────────────────────

enum _Role { user, bot }

class _Message {
  final _Role role;
  final String text;
  final Map<String, dynamic>? plan;

  const _Message({required this.role, required this.text, this.plan});

  Map<String, dynamic> toHistory() => {
        'role': role == _Role.user ? 'user' : 'assistant',
        'content': text,
      };

  Map<String, dynamic> toJson() => {
        'role': role == _Role.user ? 'user' : 'bot',
        'text': text,
        if (plan != null) 'plan': plan,
      };

  static _Message fromJson(Map<String, dynamic> json) => _Message(
        role: json['role'] == 'user' ? _Role.user : _Role.bot,
        text: json['text'] as String? ?? '',
        plan: json['plan'] as Map<String, dynamic>?,
      );
}

// ── Screen ────────────────────────────────────────────────────────────────────

class DayOutScreen extends StatefulWidget {
  final Map<String, dynamic>? initialPlan;
  final Map<String, dynamic>? initialProfile;
  final String? initialWelcomeMessage;

  const DayOutScreen({
    super.key,
    this.initialPlan,
    this.initialProfile,
    this.initialWelcomeMessage,
  });

  @override
  State<DayOutScreen> createState() => _DayOutScreenState();
}

class _DayOutScreenState extends State<DayOutScreen>
    with TickerProviderStateMixin {
  final _messages = <_Message>[];
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();
  bool _isLoading = false;
  bool _isRestoring = false;
  bool _isCompleting = false;
  Map<String, dynamic>? _currentPlan;
  Map<String, dynamic>? _profile;
  String _userName = 'Traveller';
  Timer? _autoSaveTimer;

  late AnimationController _dotController;

  static const _amber = Color(0xFFFF8C42);

  @override
  void initState() {
    super.initState();
    _dotController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
    _initScreen();
  }

  Future<void> _initScreen() async {
    final name = await AuthService.getUserName();
    final firstName = name.split(' ').first;
    if (!mounted) return;
    setState(() => _userName = firstName);

    // Fresh plan just generated — display it and save as new active session
    if (widget.initialPlan != null) {
      _currentPlan = widget.initialPlan;
      _profile = widget.initialProfile;
      final welcome = widget.initialWelcomeMessage ??
          "Your day out plan is ready, $firstName! "
          "Feel free to ask me to adjust any part of it — destination, duration, budget, or activities.";
      _addBotMessage(welcome, plan: _currentPlan);
      final weatherWarning = _currentPlan?['weather_warning'] as String?;
      if (weatherWarning != null) _addBotMessage(weatherWarning);
      _scheduleAutoSave();
      return;
    }

    // Try to restore existing session from backend
    setState(() => _isRestoring = true);
    try {
      final token = await AuthService.getToken();
      if (token == null || token.isEmpty) {
        if (mounted) {
          setState(() => _isRestoring = false);
          _greet(firstName);
        }
        return;
      }

      final session = await ApiService.getActiveDayOut(token: token);
      if (!mounted) return;

      if (session != null && session['plan'] != null) {
        final plan = session['plan'] as Map<String, dynamic>;
        final profile = session['profile'] as Map<String, dynamic>?;
        final history = session['chat_history'] as List<dynamic>?;

        _currentPlan = plan;
        _profile = profile;

        final msgs = history
                ?.cast<Map<String, dynamic>>()
                .map((m) => _Message.fromJson(m))
                .toList() ??
            [];

        if (msgs.isNotEmpty) {
          setState(() {
            _messages.addAll(msgs);
            _isRestoring = false;
          });
          _scrollToBottom();
        } else {
          setState(() => _isRestoring = false);
          _addBotMessage(
            "Welcome back, $firstName! Here's your saved day plan. Feel free to ask me to adjust anything.",
            plan: _currentPlan,
          );
        }
      } else {
        setState(() => _isRestoring = false);
        _greet(firstName);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isRestoring = false);
        _greet(firstName);
      }
    }
  }

  void _greet(String firstName) {
    _addBotMessage(
      "Hi $firstName! Ready to plan an amazing day out in Sri Lanka?\n\n"
      "Do you have a specific place in mind, or would you like me to "
      "suggest somewhere perfect for you?",
    );
  }

  void _scheduleAutoSave() {
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(seconds: 2), _autoSave);
  }

  Future<void> _autoSave() async {
    if (_currentPlan == null) return;
    try {
      final token = await AuthService.getToken();
      if (token == null || token.isEmpty) return;
      await ApiService.saveActiveDayOut(
        token: token,
        data: {
          'plan': _currentPlan,
          'profile': _profile,
          'chat_history': _messages.map((m) => m.toJson()).toList(),
        },
      );
    } catch (_) {
      // Best-effort — don't surface save errors to user
    }
  }

  Future<void> _endDayOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A2035),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('End Day Out?',
            style: TextStyle(color: Color(0xFFFDFFFC), fontSize: 16)),
        content: const Text(
          'This will clear your active day out session. Hope you have a great day!',
          style: TextStyle(color: Color(0xFFCCCCCC), fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel',
                style: TextStyle(color: Color(0xFF888888))),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('End Day Out',
                style: TextStyle(
                    color: _amber, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isCompleting = true);

    try {
      final token = await AuthService.getToken();
      if (token != null && token.isNotEmpty) {
        await ApiService.clearActiveDayOut(token: token);
      }
      if (mounted) {
        _autoSaveTimer?.cancel();
        setState(() {
          _messages.clear();
          _currentPlan = null;
          _profile = null;
          _isCompleting = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Day out ended! Hope you had an amazing time.'),
            backgroundColor: Color(0xFFFF8C42),
          ),
        );
        _greet(_userName);
      }
    } catch (_) {
      if (mounted) setState(() => _isCompleting = false);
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

  void _addBotMessage(String text, {Map<String, dynamic>? plan}) {
    setState(() {
      _messages.add(_Message(role: _Role.bot, text: text, plan: plan));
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
          .where((m) => m.role == _Role.user || m.plan == null)
          .map((m) => m.toHistory())
          .toList();

      final response = await ApiService.sendDayOutChatMessage(
        message: text,
        history: history,
        currentPlan: _currentPlan,
        profile: _profile,
      );

      final reply = response['reply'] as String? ?? '';
      final isComplete = response['is_complete'] as bool? ?? false;

      if (response['profile'] != null) {
        _profile = response['profile'] as Map<String, dynamic>;
      }

      Map<String, dynamic>? plan;
      if (isComplete && response['plan'] != null) {
        plan = response['plan'] as Map<String, dynamic>;
        _currentPlan = plan;
        _scheduleAutoSave();
      }

      if (mounted) {
        setState(() => _isLoading = false);
        _addBotMessage(reply, plan: plan);
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        _addBotMessage('Sorry, something went wrong: ${e.message}');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
        _addBotMessage('Connection error. Please check your network and try again.');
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
    final hasPlan = _currentPlan != null;
    return AppBar(
      backgroundColor: const Color(0xFF141115),
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new, color: _amber, size: 18),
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
                colors: [_amber, Color(0xFFFFB347)],
              ),
              boxShadow: [
                BoxShadow(
                  color: _amber.withValues(alpha: 0.4),
                  blurRadius: 8,
                ),
              ],
            ),
            child: const Icon(Icons.wb_sunny_outlined,
                color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Day Out Planner',
                style: TextStyle(
                  color: Color(0xFFFDFFFC),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                hasPlan ? 'Plan ready' : 'Finding your perfect day',
                style: TextStyle(
                  color: hasPlan ? _amber : const Color(0xFF888888),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        if (hasPlan) ...[
          if (_isCompleting)
            const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    color: _amber, strokeWidth: 2),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.check_circle_outline_rounded,
                  color: _amber, size: 20),
              tooltip: 'End day out',
              onPressed: _endDayOut,
            ),
          IconButton(
            icon: const Icon(Icons.refresh, color: _amber, size: 20),
            tooltip: 'Start over',
            onPressed: _confirmReset,
          ),
        ],
        const SizedBox(width: 4),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(
          height: 1,
          color: _amber.withValues(alpha: 0.2),
        ),
      ),
    );
  }

  void _confirmReset() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A2035),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Start over?',
            style: TextStyle(color: Color(0xFFFDFFFC), fontSize: 16)),
        content: const Text(
          'This will clear the current plan and start fresh.',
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
              _autoSaveTimer?.cancel();
              try {
                final token = await AuthService.getToken();
                if (token != null && token.isNotEmpty) {
                  await ApiService.clearActiveDayOut(token: token);
                }
              } catch (_) {}
              if (!mounted) return;
              setState(() {
                _messages.clear();
                _currentPlan = null;
                _profile = null;
              });
              _addBotMessage(
                "Let's plan another great day out, $_userName!\n\n"
                "Do you have a destination in mind, or shall I suggest somewhere?",
              );
            },
            child: const Text('Start over', style: TextStyle(color: _amber)),
          ),
        ],
      ),
    );
  }

  // ── Message list ──────────────────────────────────────────────────────────

  Widget _buildMessageList() {
    if (_isRestoring) {
      return const Center(
        child: CircularProgressIndicator(color: _amber),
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

  Widget _buildMessageItem(_Message msg) {
    final isUser = msg.role == _Role.user;
    return Padding(
      padding: EdgeInsets.only(
        top: 6,
        bottom: msg.plan != null ? 2 : 6,
        left: isUser ? 48 : 0,
        right: isUser ? 0 : 48,
      ),
      child: Column(
        crossAxisAlignment:
            isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          _buildBubble(msg.text, isUser),
          if (msg.plan != null) ...[
            const SizedBox(height: 8),
            DayOutPlanCard(data: msg.plan!),
          ],
        ],
      ),
    );
  }

  Widget _buildBubble(String text, bool isUser) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        gradient: isUser
            ? const LinearGradient(
                colors: [_amber, Color(0xFFFFB347)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: isUser ? null : const Color(0xFF1A2035),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(isUser ? 18 : 4),
          bottomRight: Radius.circular(isUser ? 4 : 18),
        ),
        border: isUser
            ? null
            : Border.all(
                color: _amber.withValues(alpha: 0.2),
                width: 1,
              ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: isUser ? Colors.white : const Color(0xFFE6E6E6),
          fontSize: 13,
          height: 1.5,
        ),
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 6, right: 48),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF1A2035),
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomRight: Radius.circular(18),
            bottomLeft: Radius.circular(4),
          ),
          border: Border.all(color: _amber.withValues(alpha: 0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) => _buildDot(i)),
        ),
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
            color: _amber.withValues(alpha: 0.8),
          ),
        );
      },
    );
  }

  // ── Suggestion chips ──────────────────────────────────────────────────────

  List<String> get _suggestions {
    if (_currentPlan != null) {
      return [
        'Change the destination',
        'More budget-friendly',
        'Make it a half day',
        'Add more activities',
        'Try a beach day instead',
        'Plan for wildlife',
      ];
    }
    if (_messages.length <= 2) {
      return [
        'Yes, I have a place in mind',
        'Suggest a nature spot',
        'Beach day',
        'Cultural experience',
        'Wildlife safari',
        'Food & cafe tour',
        'Adventure day',
      ];
    }
    return [
      'Colombo',
      'Kandy',
      'Galle',
      'Ella',
      'Sigiriya',
      'Full day',
      'Half day',
      'Own vehicle',
      'Public bus',
    ];
  }

  Widget _buildSuggestionChips() {
    final chips = _suggestions;
    if (chips.isEmpty || _isLoading) return const SizedBox.shrink();
    return SizedBox(
      height: 38,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
        itemCount: chips.length,
        itemBuilder: (_, i) {
          return GestureDetector(
            onTap: () {
              _inputController.text = chips[i];
              _sendMessage();
            },
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: _amber.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: _amber.withValues(alpha: 0.35)),
              ),
              child: Text(
                chips[i],
                style: const TextStyle(
                  color: _amber,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Input bar ─────────────────────────────────────────────────────────────

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
      decoration: BoxDecoration(
        color: const Color(0xFF141115),
        border: Border(
          top: BorderSide(color: _amber.withValues(alpha: 0.18)),
        ),
      ),
      child: Row(
        children: [
          Expanded(child: _buildInputField()),
          const SizedBox(width: 10),
          _buildSendButton(),
        ],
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
            hintText: 'Where would you like to go?',
            hintStyle:
                const TextStyle(color: Color(0xFF888888), fontSize: 13),
            filled: true,
            fillColor:
                const Color(0xFF1A2035).withValues(alpha: 0.9),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide:
                  BorderSide(color: _amber.withValues(alpha: 0.25)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(24),
              borderSide: const BorderSide(color: _amber, width: 1.2),
            ),
            contentPadding: const EdgeInsets.symmetric(
                horizontal: 18, vertical: 12),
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
                    _amber.withValues(alpha: 0.3),
                    _amber.withValues(alpha: 0.3),
                  ],
                )
              : const LinearGradient(
                  colors: [_amber, Color(0xFFFFB347)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          boxShadow: _isLoading
              ? []
              : [
                  BoxShadow(
                    color: _amber.withValues(alpha: 0.4),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
        ),
        child: Icon(
          _isLoading ? Icons.hourglass_top_rounded : Icons.send_rounded,
          color: _isLoading
              ? const Color(0xFF888888)
              : const Color(0xFF141115),
          size: 20,
        ),
      ),
    );
  }
}
