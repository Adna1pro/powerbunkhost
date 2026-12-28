import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/state/onboarding_state.dart';
import 'package:powerbunkhost/widgets/brand_block.dart';
import 'package:powerbunkhost/widgets/otp_field.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_footer.dart';
import 'package:powerbunkhost/widgets/pb_header.dart';
import 'package:provider/provider.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final GlobalKey<OtpFieldState> _otpKey = GlobalKey<OtpFieldState>();

  String _code = '';
  bool _bad = false; // red boxes + error message
  bool _verified = false;
  bool _filling = false; // true while simulated auto-fill is typing
  String? _goodMsg;

  Timer? _startTimer;
  Timer? _fillTimer;
  Timer? _autoVerifyTimer;

  @override
  void initState() {
    super.initState();
    _scheduleAutofill(const Duration(milliseconds: 600));
  }

  @override
  void dispose() {
    _stopAutofill();
    super.dispose();
  }

  // ---------- simulated SMS auto-fill (debug service only) ----------

  void _scheduleAutofill(Duration delay) {
    final String? demo =
        context.read<OnboardingState>().otpService.debugAutofillCode;
    if (demo == null) return; // real service: no simulation
    _startTimer?.cancel();
    _startTimer = Timer(delay, () {
      if (!mounted || _code.isNotEmpty) return;
      _fill(demo);
    });
  }

  void _fill(String demo) {
    _fillTimer?.cancel();
    int k = 0;
    _filling = true;
    _fillTimer = Timer.periodic(const Duration(milliseconds: 150), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      k++;
      _otpKey.currentState?.setCode(demo.substring(0, k));
      if (k >= demo.length) {
        t.cancel();
        _filling = false;
        setState(() => _goodMsg = 'Verifying your number…');
        // Mock service only: press "Verify and continue" by itself so the
        // user does not have to touch anything.
        _autoVerifyTimer?.cancel();
        _autoVerifyTimer = Timer(const Duration(milliseconds: 450), () {
          if (mounted && _code.length == 6) _verify();
        });
      }
    });
  }

  void _stopAutofill() {
    _startTimer?.cancel();
    _fillTimer?.cancel();
    _autoVerifyTimer?.cancel();
    _filling = false;
  }

  // ---------- actions ----------

  void _onCodeChanged(String code) {
    setState(() {
      _code = code;
      if (!_filling) {
        _bad = false;
        _goodMsg = null;
      }
    });
    if (!_filling) context.read<OnboardingState>().clearOtpError();
  }

  Future<void> _verify() async {
    final s = context.read<OnboardingState>();
    if (_code.length != 6 || s.verifying || _verified) return;
    _stopAutofill();
    FocusScope.of(context).unfocus();

    final VerifyResult r = await s.verifyOtp(_code);
    if (!mounted) return;

    switch (r) {
      case VerifyResult.success:
        setState(() {
          _verified = true;
          _bad = false;
        });
        await Future<void>.delayed(const Duration(milliseconds: 650));
        if (mounted) s.goTo(OnboardingStep.dashboard);
      case VerifyResult.wrong:
        setState(() => _bad = true);
        _otpKey.currentState?.shake();
      case VerifyResult.tooMany:
      case VerifyResult.failed:
        setState(() => _bad = true);
    }
  }

  Future<void> _resend() async {
    final s = context.read<OnboardingState>();
    if (s.sending) return;
    _stopAutofill();
    setState(() {
      _bad = false;
      _goodMsg = null;
    });
    s.clearOtpError();
    _otpKey.currentState?.clear(refocus: false);
    final bool ok = await s.sendOtp();
    if (ok && mounted) _scheduleAutofill(Duration.zero);
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final s = context.watch<OnboardingState>();
    // Demo mode (no real SMS yet): the code fills in by itself and the
    // user cannot type. Real services return null here, which turns the
    // boxes back into normal input automatically.
    final bool demoMode = s.otpService.debugAutofillCode != null;

    // Message line: error first, then resend failure, then "detected".
    String? msg;
    bool good = false;
    if (_bad && s.otpError != null) {
      msg = s.otpError;
    } else if (s.sendError != null) {
      msg = s.sendError;
    } else if (_goodMsg != null) {
      msg = _goodMsg;
      good = true;
    }

    return Scaffold(
      backgroundColor: PbColors.cream,
      body: SafeArea(
        bottom: false,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusScope.of(context).unfocus(),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PbHeader(onBack: s.back),
                      const BrandBlock(size: 88),
                      const SizedBox(height: 22),
                      Text('Verify your number', style: PbText.h1),
                      const SizedBox(height: 8),
                      Text.rich(
                        TextSpan(
                          style: PbText.body,
                          children: [
                            TextSpan(
                              text: demoMode
                                  ? 'Confirming '
                                  : 'We sent a 6-digit code to ',
                            ),
                            TextSpan(
                              text: '${s.countryCode} ${s.formattedPhone}',
                              style: TextStyle(
                                color: PbColors.indigo,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            TextSpan(text: demoMode ? '. One moment.' : '.'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 26),
                      OtpField(
                        key: _otpKey,
                        hasError: _bad,
                        enabled: !_verified && !s.verifying && !demoMode,
                        onChanged: _onCodeChanged,
                        onUserInteraction: _stopAutofill,
                      ),
                      Container(
                        constraints: const BoxConstraints(minHeight: 22),
                        margin: const EdgeInsets.only(top: 12),
                        alignment: Alignment.centerLeft,
                        child: AnimatedSwitcher(
                          duration: PbMotion.quick,
                          child: msg == null
                              ? const SizedBox.shrink()
                              : Text(
                            msg,
                            key: ValueKey(msg),
                            style: PbText.message.copyWith(
                              color: good
                                  ? PbColors.blue
                                  : PbColors.error,
                            ),
                          ),
                        ),
                      ),
                      if (!demoMode)
                        Padding(
                          padding: const EdgeInsets.only(top: 18),
                          child: _ResendRow(
                            seconds: s.resendSeconds,
                            sending: s.sending,
                            onResend: _resend,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              PbFooter(
                child: PbButton(
                  label: _verified ? 'Verified' : 'Verify and continue',
                  icon: _verified ? LucideIcons.check : null,
                  color: _verified ? PbColors.blue : PbColors.brand,
                  loading: s.verifying,
                  onPressed: _verified
                      ? () {}
                      : (_code.length == 6 ? _verify : null),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResendRow extends StatelessWidget {
  const _ResendRow({
    required this.seconds,
    required this.sending,
    required this.onResend,
  });

  final int seconds;
  final bool sending;
  final VoidCallback onResend;

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(
      fontFamily: PbText.family,
      fontSize: 14.5,
      fontWeight: FontWeight.w500,
      color: PbColors.muted,
    );

    if (sending) return Text('Sending code…', style: muted);
    if (seconds > 0) {
      return Text(
        'Resend OTP in 0:${seconds.toString().padLeft(2, '0')}',
        style: muted,
      );
    }
    return PbPressable(
      onTap: onResend,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text('Resend OTP', style: PbText.link),
      ),
    );
  }
}