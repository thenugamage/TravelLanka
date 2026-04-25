import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'sign_in_screen.dart';

enum _CodeState { initial, countdown, canResend }

class VerificationScreen extends StatefulWidget {
  final String email;
  const VerificationScreen({super.key, required this.email});

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  final List<TextEditingController> _phoneCtrl =
      List.generate(4, (_) => TextEditingController());
  final List<FocusNode> _phoneFocus =
      List.generate(4, (_) => FocusNode());
  _CodeState _phoneState = _CodeState.initial;
  Timer? _phoneTimer;
  int _phoneSeconds = 60;

  final List<TextEditingController> _emailCtrl =
      List.generate(4, (_) => TextEditingController());
  final List<FocusNode> _emailFocus =
      List.generate(4, (_) => FocusNode());
  _CodeState _emailState = _CodeState.initial;
  Timer? _emailTimer;
  int _emailSeconds = 60;

  @override
  void dispose() {
    for (final c in [..._phoneCtrl, ..._emailCtrl]) {
      c.dispose();
    }
    for (final f in [..._phoneFocus, ..._emailFocus]) {
      f.dispose();
    }
    _phoneTimer?.cancel();
    _emailTimer?.cancel();
    super.dispose();
  }

  void _startCountdown({required bool isPhone}) {
    if (isPhone) {
      _phoneTimer?.cancel();
      setState(() {
        _phoneState = _CodeState.countdown;
        _phoneSeconds = 60;
      });
      _phoneTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        setState(() {
          _phoneSeconds--;
          if (_phoneSeconds <= 0) {
            t.cancel();
            _phoneState = _CodeState.canResend;
          }
        });
      });
    } else {
      _emailTimer?.cancel();
      setState(() {
        _emailState = _CodeState.countdown;
        _emailSeconds = 60;
      });
      _emailTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        setState(() {
          _emailSeconds--;
          if (_emailSeconds <= 0) {
            t.cancel();
            _emailState = _CodeState.canResend;
          }
        });
      });
    }
  }

  void _showInfoDialog(bool isPhone) {
    final message = isPhone
        ? 'The verification code will be sent to the phone number that you registered'
        : 'The verification code will be sent to the Email that you registered';

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
              decoration: BoxDecoration(
                color: const Color(0xFF1C2E26).withValues(alpha: 0.9),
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
                            color: Color(0xFFFFC107),
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        child: GestureDetector(
                          onTap: () => Navigator.pop(ctx),
                          child: const Icon(
                            Icons.close,
                            color: Colors.red,
                            size: 22,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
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

  Color _bubbleColor(bool isPhone) {
    final state = isPhone ? _phoneState : _emailState;
    return state == _CodeState.initial
        ? const Color(0xFFE84040)
        : const Color(0xFF50D4B0);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          _buildBackground(),
          SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 12),
                _buildTitle(),
                const SizedBox(height: 12),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _buildCard(),
                  ),
                ),
                const SizedBox(height: 16),
                _buildBackButton(),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackground() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF58C8D8),
            Color(0xFF48A890),
            Color(0xFF3D8860),
            Color(0xFF567848),
            Color(0xFF384E28),
          ],
          stops: [0.0, 0.25, 0.5, 0.75, 1.0],
        ),
      ),
    );
  }

  Widget _buildTitle() {
    return Text(
      'Verification',
      style: GoogleFonts.dancingScript(
        fontSize: 46,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    );
  }

  Widget _buildCard() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(32),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 28, 16, 32),
          decoration: BoxDecoration(
            color: const Color(0xFF1C2E26).withValues(alpha: 0.68),
            borderRadius: BorderRadius.circular(32),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildOtpSection(isPhone: true),
              const SizedBox(height: 26),
              _buildOtpSection(isPhone: false),
              const SizedBox(height: 34),
              Center(child: _buildFinishButton()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOtpSection({required bool isPhone}) {
    final controllers = isPhone ? _phoneCtrl : _emailCtrl;
    final focusNodes = isPhone ? _phoneFocus : _emailFocus;
    final state = isPhone ? _phoneState : _emailState;
    final seconds = isPhone ? _phoneSeconds : _emailSeconds;
    final color = _bubbleColor(isPhone);
    final title = isPhone ? 'Verify Phone Number' : 'Verify Email';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 7),
            GestureDetector(
              onTap: () => _showInfoDialog(isPhone),
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white70, width: 1.5),
                ),
                child: const Center(
                  child: Text(
                    'i',
                    style: TextStyle(
                      color: Colors.white70,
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
        const SizedBox(height: 14),
        Row(
          children: [
            ...List.generate(4, (i) => Padding(
              padding: EdgeInsets.only(right: i < 3 ? 7.0 : 0),
              child: _buildBubble(
                controllers[i],
                focusNodes[i],
                i < 3 ? focusNodes[i + 1] : null,
                color,
              ),
            )),
            const Spacer(),
            _buildActionButton(state, seconds, isPhone),
          ],
        ),
      ],
    );
  }

  Widget _buildBubble(
    TextEditingController controller,
    FocusNode focusNode,
    FocusNode? nextFocus,
    Color color,
  ) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            Color.lerp(color, Colors.white, 0.38)!,
            color,
          ],
          center: const Alignment(-0.3, -0.3),
          radius: 0.88,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.65),
            blurRadius: 10,
            spreadRadius: 1,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 4,
            offset: const Offset(1, 2),
          ),
        ],
      ),
      child: ClipOval(
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          textAlign: TextAlign.center,
          textAlignVertical: TextAlignVertical.center,
          maxLength: 1,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(
            color: Colors.black87,
            fontSize: 20,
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
          onChanged: (value) {
            if (value.isNotEmpty && nextFocus != null) {
              FocusScope.of(context).requestFocus(nextFocus);
            }
          },
        ),
      ),
    );
  }

  Widget _buildActionButton(_CodeState state, int seconds, bool isPhone) {
    if (state == _CodeState.countdown) {
      final m = (seconds ~/ 60).toString().padLeft(2, '0');
      final s = (seconds % 60).toString().padLeft(2, '0');
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF286858),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          '$m:$s',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
          ),
        ),
      );
    }

    final label =
        state == _CodeState.canResend ? 'Send Again' : 'Receive code';

    return GestureDetector(
      onTap: () => _startCountdown(isPhone: isPhone),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF40C9A2),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFF1A2A22),
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildFinishButton() {
    return GestureDetector(
      onTap: () => Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const SignInScreen()),
        (_) => false,
      ),
      child: Container(
        width: 160,
        height: 50,
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF7EECD4), Color(0xFF38C9A2)],
          ),
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF38C9A2).withValues(alpha: 0.45),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: const Center(
          child: Text(
            'Finish',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1A2A22),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBackButton() {
    return GestureDetector(
      onTap: () => Navigator.pop(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 13),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(30),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.arrow_back, color: Colors.white, size: 16),
            SizedBox(width: 8),
            Text(
              'Back',
              style: TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
