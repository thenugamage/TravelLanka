import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import 'home_screen.dart';
import 'landing_page.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _rippleCtrl;
  late final AnimationController _logoCtrl;
  late final AnimationController _textCtrl;
  late final AnimationController _bgCtrl;
  late final AnimationController _dotsCtrl;

  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _titleSlide;
  late final Animation<double> _titleOpacity;
  late final Animation<double> _taglineOpacity;
  late final Animation<double> _dotsOpacity;

  @override
  void initState() {
    super.initState();

    _rippleCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();

    _logoCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _textCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _bgCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6000),
    )..repeat(reverse: true);

    _dotsCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();

    _logoScale =
        CurvedAnimation(parent: _logoCtrl, curve: Curves.elasticOut);
    _logoOpacity = CurvedAnimation(
      parent: _logoCtrl,
      curve: const Interval(0.0, 0.25, curve: Curves.easeIn),
    );
    _titleSlide = CurvedAnimation(
      parent: _textCtrl,
      curve: const Interval(0.0, 0.65, curve: Curves.easeOutCubic),
    );
    _titleOpacity = CurvedAnimation(
      parent: _textCtrl,
      curve: const Interval(0.0, 0.5),
    );
    _taglineOpacity = CurvedAnimation(
      parent: _textCtrl,
      curve: const Interval(0.35, 0.75),
    );
    _dotsOpacity = CurvedAnimation(
      parent: _textCtrl,
      curve: const Interval(0.65, 1.0),
    );

    _runSequence();
  }

  Future<void> _runSequence() async {
    final authFuture = AuthService.isLoggedIn();

    await Future.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    _logoCtrl.forward();

    await Future.delayed(const Duration(milliseconds: 750));
    if (!mounted) return;
    _textCtrl.forward();

    bool isLoggedIn;
    try {
      final results = await Future.wait<dynamic>([
        authFuture,
        Future.delayed(const Duration(milliseconds: 2500)),
      ]);
      isLoggedIn = results[0] as bool;
    } catch (_) {
      isLoggedIn = false;
    }

    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, _, _) =>
            isLoggedIn ? const HomeScreen() : const LandingPage(),
        transitionDuration: const Duration(milliseconds: 700),
        transitionsBuilder: (_, anim, _, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _rippleCtrl.dispose();
    _logoCtrl.dispose();
    _textCtrl.dispose();
    _bgCtrl.dispose();
    _dotsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedBuilder(
        animation: Listenable.merge([
          _rippleCtrl,
          _logoCtrl,
          _textCtrl,
          _bgCtrl,
          _dotsCtrl,
        ]),
        builder: (context, _) => _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final t = _bgCtrl.value;

    final c1 =
        Color.lerp(const Color(0xFF060B19), const Color(0xFF0D2137), t)!;
    final c2 =
        Color.lerp(const Color(0xFF142257), const Color(0xFF1A3A8C), t * 0.6)!;
    final c3 =
        Color.lerp(const Color(0xFF0E1320), const Color(0xFF0D2B2B), t * 0.5)!;

    return Container(
      width: size.width,
      height: size.height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c1, c2, c3],
          stops: const [0.0, 0.5, 1.0],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _RipplePainter(animValue: _rippleCtrl.value),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 3),
                _buildLogo(),
                const SizedBox(height: 32),
                _buildTitle(),
                const SizedBox(height: 12),
                _buildTagline(),
                const Spacer(flex: 3),
                _buildDots(),
                const SizedBox(height: 56),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogo() {
    final scale = _logoScale.value;
    final opacity = _logoOpacity.value.clamp(0.0, 1.0);

    return Transform.scale(
      scale: scale,
      child: Opacity(
        opacity: opacity,
        child: Container(
          width: 168,
          height: 168,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(36),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2176FF)
                    .withValues(alpha: 0.55 * opacity),
                blurRadius: 55,
                spreadRadius: 12,
              ),
              BoxShadow(
                color: const Color(0xFF40C9A2)
                    .withValues(alpha: 0.28 * opacity),
                blurRadius: 80,
                spreadRadius: -8,
                offset: const Offset(0, 24),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(36),
            child: Image.asset(
              'assets/images/launcher_icon.png',
              fit: BoxFit.cover,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTitle() {
    final slideY = (1.0 - _titleSlide.value) * 52.0;
    final opacity = _titleOpacity.value.clamp(0.0, 1.0);

    return Transform.translate(
      offset: Offset(0, slideY),
      child: Opacity(
        opacity: opacity,
        child: ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [Colors.white, Color(0xFF88CFFF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(bounds),
          blendMode: BlendMode.srcIn,
          child: Text(
            'TravelLanka',
            style: GoogleFonts.montserrat(
              fontSize: 40,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: 2.5,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTagline() {
    final opacity = _taglineOpacity.value.clamp(0.0, 1.0);
    return Opacity(
      opacity: opacity,
      child: Text(
        'Your AI Travel Companion',
        style: GoogleFonts.dancingScript(
          fontSize: 21,
          fontWeight: FontWeight.w600,
          color: Colors.white.withValues(alpha: 0.72),
        ),
      ),
    );
  }

  Widget _buildDots() {
    final visible = _dotsOpacity.value.clamp(0.0, 1.0);
    final t = _dotsCtrl.value * 2 * math.pi;

    return Opacity(
      opacity: visible,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(3, (i) {
          final phase = t - i * (2 * math.pi / 3);
          final wave = math.sin(phase);
          final dy = -wave * 7.0;
          final dotOpacity = (0.55 + wave * 0.35).clamp(0.2, 0.95);
          return Transform.translate(
            offset: Offset(0, dy),
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 5),
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: dotOpacity),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _RipplePainter extends CustomPainter {
  final double animValue;

  const _RipplePainter({required this.animValue});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.40);
    final maxR = size.width * 0.74;

    for (int i = 0; i < 3; i++) {
      final t = (animValue + i / 3.0) % 1.0;
      final radius = t * maxR;
      final opacity = (1.0 - t) * 0.20;
      if (opacity <= 0.005) continue;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Colors.white.withValues(alpha: opacity),
      );
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) => animValue != old.animValue;
}
