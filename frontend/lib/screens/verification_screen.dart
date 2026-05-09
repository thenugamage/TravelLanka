import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import '../services/api_service.dart';
import 'home_screen.dart';

enum _OtpState { idle, sending, countdown, canResend }

class VerificationScreen extends StatefulWidget {
  final String email;
  final String password;
  final String fullName;

  const VerificationScreen({
    super.key,
    required this.email,
    required this.password,
    required this.fullName,
  });

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  final List<TextEditingController> _emailCtrl =
      List.generate(6, (_) => TextEditingController());
  final List<FocusNode> _emailFocus = List.generate(6, (_) => FocusNode());
  _OtpState _emailState = _OtpState.idle;
  Timer? _emailTimer;
  int _emailSeconds = 60;

  bool _isFinishing = false;

  @override
  void initState() {
    super.initState();
    _setupBackspaceHandlers();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sendEmailOtp(isResend: false);
    });
  }

  void _setupBackspaceHandlers() {
    for (int i = 1; i < 6; i++) {
      final ctrl = _emailCtrl[i];
      final prev = _emailFocus[i - 1];
      _emailFocus[i].onKeyEvent = (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.backspace &&
            ctrl.text.isEmpty) {
          FocusScope.of(context).requestFocus(prev);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      };
    }
  }

  @override
  void dispose() {
    for (final c in _emailCtrl) { c.dispose(); }
    for (final f in _emailFocus) { f.dispose(); }
    _emailTimer?.cancel();
    super.dispose();
  }

  void _startCountdown() {
    _emailTimer?.cancel();
    setState(() {
      _emailState = _OtpState.countdown;
      _emailSeconds = 60;
    });
    _emailTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() {
        _emailSeconds--;
        if (_emailSeconds <= 0) {
          t.cancel();
          _emailState = _OtpState.canResend;
        }
      });
    });
  }

  Future<void> _sendEmailOtp({required bool isResend}) async {
    if (_emailState == _OtpState.sending || _emailState == _OtpState.countdown) return;
    setState(() => _emailState = _OtpState.sending);
    try {
      await AuthService.sendEmailOtp(email: widget.email);
      if (!mounted) return;
      _startCountdown();
      if (isResend) _showSnack('New code sent to ${widget.email}', ok: true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _emailState = _OtpState.canResend);
      _showSnack(e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _emailState = _OtpState.canResend);
      _showSnack('Could not send email code. Is the server running?');
    }
  }

  Future<void> _finish() async {
    final emailCode = _emailCtrl.map((c) => c.text).join();
    if (emailCode.length < 6) {
      _showSnack('Enter the 6-digit code sent to your email.');
      return;
    }

    setState(() => _isFinishing = true);
    try {
      // 1. Verify email OTP against backend.
      await AuthService.verifyEmailOtp(email: widget.email, code: emailCode);

      // 2. Register the user in the backend.
      await AuthService.register(
        email: widget.email,
        password: widget.password,
        fullName: widget.fullName,
      );

      // 3. Auto-login → stores JWT in SharedPreferences.
      await AuthService.loginAndSave(
        email: widget.email,
        password: widget.password,
      );

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (_) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isFinishing = false);
      _showSnack(e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isFinishing = false);
      _showSnack('Something went wrong. Please try again.');
    }
  }

  void _showSnack(String msg, {bool ok = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: ok ? const Color(0xFF40C9A2) : Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showInfoDialog() {
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Container(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
              decoration: BoxDecoration(
                color: const Color(0xFF141115).withValues(alpha: 0.88),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      const Center(
                        child: Text(
                          'Information',
                          style: TextStyle(
                            color: Color(0xFF2AB2DB),
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        child: GestureDetector(
                          onTap: () => Navigator.pop(ctx),
                          child: const Icon(Icons.close, color: Colors.red, size: 22),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'A 6-digit code was sent to ${widget.email}.\nEnter it above, then tap Finish.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFFE6E6E6),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      height: 1.55,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/verfication-page.png', fit: BoxFit.cover),
          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 18),
                Text(
                  'Verification',
                  style: GoogleFonts.dancingScript(
                    fontSize: 48,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF000000),
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _buildCard(),
                  ),
                ),
                const SizedBox(height: 16),
                _buildBackButton(),
                const SizedBox(height: 28),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
          decoration: BoxDecoration(
            color: const Color(0xFF141115).withValues(alpha: 0.70),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ──────────────────────────────────────────────────────
              Row(
                children: [
                  const Text(
                    'Verify Email',
                    style: TextStyle(
                      color: Color(0xFFFFFFFF),
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _showInfoDialog,
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF2AB2DB),
                          width: 1.5,
                        ),
                      ),
                      child: const Center(
                        child: Text(
                          'i',
                          style: TextStyle(
                            color: Color(0xFF2AB2DB),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                widget.email,
                style: const TextStyle(
                  color: Color(0xFF2AB2DB),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 12),

              // ── 6 OTP bubbles ────────────────────────────────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(
                  6,
                  (i) => _buildBubble(
                    _emailCtrl[i],
                    _emailFocus[i],
                    i < 5 ? _emailFocus[i + 1] : null,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: _buildActionWidget(),
              ),

              const SizedBox(height: 32),
              Center(child: _buildFinishButton()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBubble(
    TextEditingController ctrl,
    FocusNode focus,
    FocusNode? next,
  ) {
    const accent = Color(0xFF2AB2DB);
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: accent.withValues(alpha: 0.20),
            border: Border.all(color: accent, width: 1.5),
          ),
          child: TextField(
            controller: ctrl,
            focusNode: focus,
            textAlign: TextAlign.center,
            textAlignVertical: TextAlignVertical.center,
            maxLength: 1,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(
              color: Color(0xFFFDFFFC),
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
            decoration: const InputDecoration(
              counterText: '',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: EdgeInsets.zero,
              isDense: true,
            ),
            onChanged: (v) {
              if (v.isNotEmpty && next != null) {
                FocusScope.of(context).requestFocus(next);
              }
            },
          ),
        ),
      ),
    );
  }

  Widget _buildActionWidget() {
    const accent = Color(0xFF2AB2DB);
    switch (_emailState) {
      case _OtpState.sending:
        return const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2, color: accent),
        );

      case _OtpState.countdown:
        final m = (_emailSeconds ~/ 60).toString().padLeft(2, '0');
        final s = (_emailSeconds % 60).toString().padLeft(2, '0');
        return ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF141115).withValues(alpha: 0.70),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: accent.withValues(alpha: 0.5),
                ),
              ),
              child: Text(
                '$m:$s',
                style: const TextStyle(
                  color: accent,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
            ),
          ),
        );

      case _OtpState.idle:
      case _OtpState.canResend:
        final label = _emailState == _OtpState.canResend ? 'Send Again' : 'Send code';
        return GestureDetector(
          onTap: () => _sendEmailOtp(isResend: true),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFA3F7B5), Color(0xFF40C9A2)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF40C9A2).withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF000000),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        );
    }
  }

  Widget _buildFinishButton() {
    return GestureDetector(
      onTap: _isFinishing ? null : _finish,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            width: 170,
            height: 50,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _isFinishing
                    ? [const Color(0xFF80D4B0), const Color(0xFF60B090)]
                    : [const Color(0xFFA3F7B5), const Color(0xFF40C9A2)],
              ),
              borderRadius: BorderRadius.circular(30),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF40C9A2).withValues(alpha: 0.4),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Center(
              child: _isFinishing
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Color(0xFF141115),
                      ),
                    )
                  : const Text(
                      'Finish',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF000000),
                        letterSpacing: 0.3,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBackButton() {
    return GestureDetector(
      onTap: () => Navigator.pop(context),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF141115).withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(30),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.arrow_back, color: Color(0xFFCCCCCC), size: 16),
                SizedBox(width: 8),
                Text(
                  'Back',
                  style: TextStyle(
                    color: Color(0xFFCCCCCC),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
