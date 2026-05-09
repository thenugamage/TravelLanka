import 'dart:async';
import 'dart:ui';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import '../services/api_service.dart';
import 'home_screen.dart';

class EmailVerificationScreen extends StatefulWidget {
  final String email;
  final String password;
  final String fullName;

  const EmailVerificationScreen({
    super.key,
    required this.email,
    required this.password,
    required this.fullName,
  });

  @override
  State<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  bool _isChecking = false;
  bool _isResending = false;
  int _resendCooldown = 60;

  Timer? _countdownTimer;
  Timer? _autoCheckTimer;

  @override
  void initState() {
    super.initState();
    _startCountdown();
    _startAutoCheck();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _autoCheckTimer?.cancel();
    super.dispose();
  }

  // ── Countdown for resend button ──────────────────────────────────────────

  void _startCountdown() {
    _countdownTimer?.cancel();
    setState(() => _resendCooldown = 60);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() {
        if (_resendCooldown > 0) {
          _resendCooldown--;
        } else {
          t.cancel();
        }
      });
    });
  }

  // ── Auto-check every 5 seconds ───────────────────────────────────────────

  void _startAutoCheck() {
    _autoCheckTimer?.cancel();
    _autoCheckTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (!mounted) return;
      await _checkVerification(silent: true);
    });
  }

  // ── Check if Firebase has confirmed the email ────────────────────────────

  Future<void> _checkVerification({bool silent = false}) async {
    if (_isChecking) return;
    if (!silent) setState(() => _isChecking = true);

    try {
      await FirebaseAuth.instance.currentUser?.reload();
      final verified =
          FirebaseAuth.instance.currentUser?.emailVerified ?? false;

      if (verified) {
        _autoCheckTimer?.cancel();
        _countdownTimer?.cancel();
        await _completeRegistration();
      } else if (!silent) {
        _showSnack('Email not yet verified. Please check your inbox.');
      }
    } catch (_) {
      if (!silent) _showSnack('Could not check verification. Please try again.');
    } finally {
      if (mounted && !silent) setState(() => _isChecking = false);
    }
  }

  // ── Register in backend + auto-login once Firebase says verified ─────────

  Future<void> _completeRegistration() async {
    if (!mounted) return;
    setState(() => _isChecking = true);

    try {
      // Register in the backend. If the record already exists (e.g. the
      // Firebase user was re-used after a backend-only account deletion),
      // skip registration and go straight to login.
      try {
        await AuthService.register(
          email: widget.email,
          password: widget.password,
          fullName: widget.fullName,
        );
      } on ApiException catch (e) {
        if (!e.message.toLowerCase().contains('already exists')) rethrow;
      }

      // Login and persist the JWT.
      await AuthService.loginAndSave(
        email: widget.email,
        password: widget.password,
      );

      // Delete the Firebase user — it was only needed to send the verification
      // email. The backend DB is the single source of truth for all users.
      // Re-authenticate first because delete() is a sensitive operation and
      // Firebase may reject it if the session is not fresh enough.
      try {
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          final credential = EmailAuthProvider.credential(
            email: widget.email,
            password: widget.password,
          );
          await user.reauthenticateWithCredential(credential);
          await user.delete();
        }
      } catch (_) {
        // If delete still fails, sign out so at least the local session is
        // cleared. The Firebase user will be re-used and deleted next time.
        try { await FirebaseAuth.instance.signOut(); } catch (_) {}
      }

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
        (_) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isChecking = false);
      _showSnack(e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isChecking = false);
      _showSnack('Registration failed. Please try again.');
    }
  }

  // ── Resend verification email ─────────────────────────────────────────────

  Future<void> _resendEmail() async {
    if (_resendCooldown > 0 || _isResending) return;
    setState(() => _isResending = true);

    try {
      await FirebaseAuth.instance.currentUser?.sendEmailVerification();
      if (!mounted) return;
      _showSnack('Verification email sent!', ok: true);
      _startCountdown();
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      _showSnack(
        e.code == 'too-many-requests'
            ? 'Too many requests. Please wait a moment.'
            : 'Failed to send email. Try again later.',
      );
    } catch (_) {
      if (!mounted) return;
      _showSnack('Failed to send email. Try again later.');
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  void _showSnack(String msg, {bool ok = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: ok ? const Color(0xFF40C9A2) : Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/verfication-page.png', fit: BoxFit.cover),
          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 18),
                Text(
                  'Verify Email',
                  style: GoogleFonts.dancingScript(
                    fontSize: 48,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF000000),
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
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
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 36),
          decoration: BoxDecoration(
            color: const Color(0xFF141115).withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            children: [
              // ── Envelope icon ──────────────────────────────────────────────
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF2AB2DB).withValues(alpha: 0.15),
                  border: Border.all(color: const Color(0xFF2AB2DB), width: 1.5),
                ),
                child: const Icon(
                  Icons.mark_email_unread_outlined,
                  color: Color(0xFF2AB2DB),
                  size: 38,
                ),
              ),
              const SizedBox(height: 20),

              const Text(
                'Check Your Inbox',
                style: TextStyle(
                  color: Color(0xFFFFFFFF),
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),

              Text(
                'We sent a verification link to',
                style: TextStyle(
                  color: const Color(0xFFCCCCCC).withValues(alpha: 0.85),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.email,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF2AB2DB),
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Click the link in the email to verify your account,\nthen tap the button below.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: const Color(0xFFCCCCCC).withValues(alpha: 0.75),
                  fontSize: 13,
                  height: 1.55,
                ),
              ),

              const SizedBox(height: 30),

              // ── I Have Verified ────────────────────────────────────────────
              _buildPrimaryButton(
                label: 'I Have Verified',
                isLoading: _isChecking,
                onTap: () => _checkVerification(silent: false),
              ),
              const SizedBox(height: 14),

              // ── Resend ─────────────────────────────────────────────────────
              _buildResendButton(),

              const SizedBox(height: 22),

              // ── Auto-check indicator ───────────────────────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 10,
                    height: 10,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.5,
                      color: const Color(0xFF40C9A2).withValues(alpha: 0.55),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Checking automatically…',
                    style: TextStyle(
                      color: const Color(0xFF40C9A2).withValues(alpha: 0.55),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPrimaryButton({
    required String label,
    required bool isLoading,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: isLoading ? null : onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            width: double.infinity,
            height: 52,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isLoading
                    ? [const Color(0xFF80D4B0), const Color(0xFF60B090)]
                    : [const Color(0xFFA3F7B5), const Color(0xFF40C9A2)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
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
              child: isLoading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Color(0xFF141115),
                      ),
                    )
                  : Text(
                      label,
                      style: const TextStyle(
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

  Widget _buildResendButton() {
    final canResend = _resendCooldown == 0 && !_isResending;
    return GestureDetector(
      onTap: canResend ? _resendEmail : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            width: double.infinity,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFF141115).withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: canResend
                    ? const Color(0xFF2AB2DB)
                    : const Color(0xFF2AB2DB).withValues(alpha: 0.3),
                width: 1.5,
              ),
            ),
            child: Center(
              child: _isResending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF2AB2DB),
                      ),
                    )
                  : Text(
                      _resendCooldown > 0
                          ? 'Resend in ${_resendCooldown}s'
                          : 'Resend Verification Email',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: canResend
                            ? const Color(0xFF2AB2DB)
                            : const Color(0xFF2AB2DB).withValues(alpha: 0.4),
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
      onTap: () async {
        // Clean up the unverified Firebase user so the email can be reused.
        try {
          await FirebaseAuth.instance.currentUser?.delete();
        } catch (_) {}
        if (!mounted) return;
        Navigator.pop(context);
      },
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
