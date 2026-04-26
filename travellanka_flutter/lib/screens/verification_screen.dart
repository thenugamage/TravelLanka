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
  final List<FocusNode> _phoneFocus = List.generate(4, (_) => FocusNode());
  _CodeState _phoneState = _CodeState.initial;
  Timer? _phoneTimer;
  int _phoneSeconds = 60;

  final List<TextEditingController> _emailCtrl =
      List.generate(4, (_) => TextEditingController());
  final List<FocusNode> _emailFocus = List.generate(4, (_) => FocusNode());
  _CodeState _emailState = _CodeState.initial;
  Timer? _emailTimer;
  int _emailSeconds = 60;

  @override
  void dispose() {
    for (final c in [..._phoneCtrl, ..._emailCtrl]) { c.dispose(); }
    for (final f in [..._phoneFocus, ..._emailFocus]) { f.dispose(); }
    _phoneTimer?.cancel();
    _emailTimer?.cancel();
    super.dispose();
  }

  void _startCountdown({required bool isPhone}) {
    if (isPhone) {
      _phoneTimer?.cancel();
      setState(() { _phoneState = _CodeState.countdown; _phoneSeconds = 60; });
      _phoneTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        setState(() {
          _phoneSeconds--;
          if (_phoneSeconds <= 0) { t.cancel(); _phoneState = _CodeState.canResend; }
        });
      });
    } else {
      _emailTimer?.cancel();
      setState(() { _emailState = _CodeState.countdown; _emailSeconds = 60; });
      _emailTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        setState(() {
          _emailSeconds--;
          if (_emailSeconds <= 0) { t.cancel(); _emailState = _CodeState.canResend; }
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
                          child: const Icon(Icons.close,
                              color: Colors.red, size: 22),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    message,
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

  Color _bubbleColor(bool isPhone) {
    final state = isPhone ? _phoneState : _emailState;
    return state == _CodeState.initial
        ? const Color(0xFF40C9A2).withValues(alpha: 0.55).withAlpha(255)
        : const Color(0xFF2AB2DB);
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
                _buildTitle(),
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

  Widget _buildTitle() {
    return Text(
      'Verification',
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
          padding: const EdgeInsets.fromLTRB(20, 30, 20, 34),
          decoration: BoxDecoration(
            color: const Color(0xFF141115).withValues(alpha: 0.70),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildOtpSection(isPhone: true),
              const SizedBox(height: 28),
              _buildOtpSection(isPhone: false),
              const SizedBox(height: 36),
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
                color: Color(0xFFFFFFFF),
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => _showInfoDialog(isPhone),
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFF40C9A2),
                    width: 1.5,
                  ),
                ),
                child: const Center(
                  child: Text(
                    'i',
                    style: TextStyle(
                      color: Color(0xFF40C9A2),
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
        const SizedBox(height: 16),
        Row(
          children: [
            ...List.generate(4, (i) => Padding(
              padding: EdgeInsets.only(right: i < 3 ? 8.0 : 0),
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
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.26),
            border: Border.all(color: color, width: 1.5),
          ),
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            textAlign: TextAlign.center,
            textAlignVertical: TextAlignVertical.center,
            maxLength: 1,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(
              color: Color(0xFFFDFFFC),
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
      ),
    );
  }

  Widget _buildActionButton(_CodeState state, int seconds, bool isPhone) {
    if (state == _CodeState.countdown) {
      final m = (seconds ~/ 60).toString().padLeft(2, '0');
      final s = (seconds % 60).toString().padLeft(2, '0');
      return ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF141115).withValues(alpha: 0.70),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFF2AB2DB).withValues(alpha: 0.5),
                width: 1,
              ),
            ),
            child: Text(
              '$m:$s',
              style: const TextStyle(
                color: Color(0xFF2AB2DB),
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 1,
              ),
            ),
          ),
        ),
      );
    }

    final label = state == _CodeState.canResend ? 'Send Again' : 'Receive code';

    return GestureDetector(
      onTap: () => _startCountdown(isPhone: isPhone),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFA3F7B5), Color(0xFF40C9A2)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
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

  Widget _buildFinishButton() {
    return GestureDetector(
      onTap: () => Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const SignInScreen()),
        (_) => false,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            width: 170,
            height: 50,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFA3F7B5), Color(0xFF40C9A2)],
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
            child: const Center(
              child: Text(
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
