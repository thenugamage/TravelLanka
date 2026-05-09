import 'dart:ui';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import 'email_verification_screen.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _usernameController        = TextEditingController();
  final _emailController           = TextEditingController();
  final _passwordController        = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm  = true;
  bool _isLoading       = false;

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _handleSignUp() async {
    final username = _usernameController.text.trim();
    final email    = _emailController.text.trim();
    final password = _passwordController.text;
    final confirm  = _confirmPasswordController.text;

    if (username.isEmpty || email.isEmpty ||
        password.isEmpty || confirm.isEmpty) {
      _showError('Please fill in all fields.');
      return;
    }
    if (username.length < 2) {
      _showError('Username must be at least 2 characters.');
      return;
    }
    if (!RegExp(r'^[\w.+-]+@[\w-]+\.[a-zA-Z]{2,}$').hasMatch(email)) {
      _showError('Please enter a valid email address.');
      return;
    }
    if (password.length < 8) {
      _showError('Password must be at least 8 characters.');
      return;
    }
    if (password != confirm) {
      _showError('Passwords do not match.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      await AuthService.registerWithFirebase(email: email, password: password);
      if (!mounted) return;
      _goToVerification(email, password, username);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      if (e.code == 'email-already-in-use') {
        // Firebase may have a leftover user from an incomplete previous attempt.
        // Try signing in with the same credentials so we can reuse it.
        await _recoverExistingAccount(email, password, username);
      } else {
        _showError(_friendlyFirebaseError(e));
      }
    } catch (_) {
      if (!mounted) return;
      _showError('Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _goToVerification(String email, String password, String username) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => EmailVerificationScreen(
          email: email,
          password: password,
          fullName: username,
        ),
      ),
    );
  }

  // When Firebase says email-already-in-use, the previous Firebase user was
  // not cleaned up (e.g. user pressed Back on verification screen and delete
  // failed). Sign in with the same credentials to recover the session, then
  // continue to the verification screen as normal.
  Future<void> _recoverExistingAccount(
      String email, String password, String username) async {
    try {
      final cred = await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: email, password: password);
      // Resend the verification email — the previous one may have expired or
      // was never received (e.g. the user never got the first email).
      if (!(cred.user?.emailVerified ?? false)) {
        await cred.user?.sendEmailVerification();
      }
      if (!mounted) return;
      _goToVerification(email, password, username);
    } on FirebaseAuthException catch (fe) {
      if (!mounted) return;
      if (fe.code == 'wrong-password' || fe.code == 'invalid-credential') {
        _showError('An account with this email already exists. Try signing in.');
      } else {
        _showError(_friendlyFirebaseError(fe));
      }
    } catch (_) {
      if (!mounted) return;
      _showError('An account with this email already exists. Try signing in.');
    }
  }

  String _friendlyFirebaseError(FirebaseAuthException e) {
    return switch (e.code) {
      'email-already-in-use'   =>
        'An account with this email already exists. Try signing in.',
      'weak-password'          => 'Password is too weak. Use at least 8 characters.',
      'invalid-email'          => 'Please enter a valid email address.',
      'network-request-failed' => 'No internet connection. Please try again.',
      _                        => e.message ?? 'Registration failed. Please try again.',
    };
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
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
          Image.asset('assets/images/signup-bg.png', fit: BoxFit.cover),
          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 18),
                _buildTitle(),
                const SizedBox(height: 16),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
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

  Widget _buildTitle() {
    return Text(
      'Sign Up',
      style: GoogleFonts.dancingScript(
        fontSize: 48,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF000000),
      ),
    );
  }

  Widget _buildCard() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(26, 30, 26, 34),
          decoration: BoxDecoration(
            color: const Color(0xFF141115).withValues(alpha: 0.70),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildFieldLabel('Username'),
              const SizedBox(height: 10),
              _buildGlassTextField(
                controller: _usernameController,
                hint: 'How should we call you?',
              ),
              const SizedBox(height: 20),
              _buildFieldLabel('E-mail'),
              const SizedBox(height: 10),
              _buildGlassTextField(
                controller: _emailController,
                hint: 'youremail@email.com',
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 20),
              _buildFieldLabel('Password'),
              const SizedBox(height: 10),
              _buildGlassPasswordField(
                controller: _passwordController,
                obscure: _obscurePassword,
                onToggle: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
              const SizedBox(height: 20),
              _buildFieldLabel('Confirm Password'),
              const SizedBox(height: 10),
              _buildGlassPasswordField(
                controller: _confirmPasswordController,
                obscure: _obscureConfirm,
                onToggle: () =>
                    setState(() => _obscureConfirm = !_obscureConfirm),
              ),
              const SizedBox(height: 30),
              _buildSignUpButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: Color(0xFFFFFFFF),
        fontSize: 15,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.2,
      ),
    );
  }

  InputDecoration _glassInputDecoration({String hint = ''}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFFCCCCCC), fontSize: 13),
      filled: true,
      fillColor: const Color(0xFF40C9A2).withValues(alpha: 0.26),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(30),
        borderSide: const BorderSide(color: Color(0xFF40C9A2), width: 1.2),
      ),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
    );
  }

  Widget _buildGlassTextField({
    required TextEditingController controller,
    String hint = '',
    TextInputType? keyboardType,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: TextField(
          controller: controller,
          keyboardType: keyboardType,
          style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 15),
          decoration: _glassInputDecoration(hint: hint),
        ),
      ),
    );
  }

  Widget _buildGlassPasswordField({
    required TextEditingController controller,
    required bool obscure,
    required VoidCallback onToggle,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(30),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: TextField(
          controller: controller,
          obscureText: obscure,
          style: const TextStyle(color: Color(0xFFFDFFFC), fontSize: 15),
          decoration: _glassInputDecoration().copyWith(
            suffixIcon: IconButton(
              icon: Icon(
                obscure ? Icons.visibility_off : Icons.visibility,
                color: const Color(0xFF40C9A2),
                size: 20,
              ),
              onPressed: onToggle,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSignUpButton() {
    return GestureDetector(
      onTap: _isLoading ? null : _handleSignUp,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            width: 170,
            height: 50,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _isLoading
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
              child: _isLoading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Color(0xFF141115),
                      ),
                    )
                  : const Text(
                      'Sign Up',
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
