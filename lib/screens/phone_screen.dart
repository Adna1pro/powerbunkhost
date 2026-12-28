import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/widgets/pb_glows.dart';
import 'package:powerbunkhost/state/onboarding_state.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_text_field.dart';
import 'package:provider/provider.dart';

class PhoneScreen extends StatefulWidget {
  const PhoneScreen({super.key});

  @override
  State<PhoneScreen> createState() => _PhoneScreenState();
}

class _PhoneScreenState extends State<PhoneScreen> {
  late final TextEditingController _controller;
  bool _saving = false;
  String? _error;

  // Rough height of everything under the illustration (heading, text, field,
  // privacy line, button, paddings). The illustration takes whatever is left,
  // so it shrinks smoothly when the keyboard rises.
  static const double _bottomBlock = 410;

  @override
  void initState() {
    super.initState();
    final s = context.read<OnboardingState>();
    _controller = TextEditingController(text: s.formattedPhone);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The number is compulsory. It is saved on the profile as typed (there is
  /// no SMS verification yet), then the host flow continues.
  Future<void> _continue() async {
    final s = context.read<OnboardingState>();
    if (!s.isPhoneValid || _saving) return;
    final String? uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final UserRepository users = context.read<UserRepository>();
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await users.setPhone(uid, s.phoneE164);
      if (mounted) s.goTo(OnboardingStep.dashboard);
    } catch (_) {
      if (mounted) {
        setState(() => _error = "Couldn't save your number. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<OnboardingState>();

    // Read the keyboard / nav-bar sizes ABOVE the Scaffold (inside it, the
    // Scaffold has already consumed the keyboard inset).
    final MediaQueryData mq = MediaQuery.of(context);
    final bool keyboardOpen = mq.viewInsets.bottom > 0;
    final double baseBottom =
        mq.padding.bottom + 12 > 28 ? mq.padding.bottom + 12 : 28;
    // Closed keyboard: lift the whole cluster (same lift as the Host/User
    // button). Open keyboard: sit just above the keyboard.
    final double bottomPad = keyboardOpen ? 14 : baseBottom + PbSpace.ctaLift;
    final double textScale = mq.textScaler.scale(1).clamp(1.0, 1.4).toDouble();

    return Scaffold(
      backgroundColor: PbColors.cream,
      resizeToAvoidBottomInset: true, // everything lifts with the keyboard
      body: PbGlowBackdrop(
        child: SafeArea(
          bottom: false,
        child: LayoutBuilder(
          builder: (context, c) {
            final double illH =
                (c.maxHeight - _bottomBlock * textScale).clamp(0.0, 420.0).toDouble();

            return GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => FocusScope.of(context).unfocus(),
              child: SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight),
                  child: Padding(
                    padding: EdgeInsets.only(bottom: bottomPad),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Illustration: full width, touches both screen edges.
                        AnimatedOpacity(
                          duration: PbMotion.quick,
                          opacity: illH < 70 ? 0 : 1,
                          child: SizedBox(
                            height: illH,
                            width: double.infinity,
                            child: Image.asset(
                              'assets/welcome_illustration.png',
                              fit: BoxFit.contain,
                              alignment: Alignment.bottomCenter,
                              errorBuilder: (_, __, ___) =>
                              const SizedBox.shrink(),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 18),
                              Text('Add your mobile number',
                                  style: PbText.h1),
                              const SizedBox(height: 8),
                              Text(
                                'We use it to contact you about your chargers.',
                                style: PbText.body,
                              ),
                              PbTextField(
                                margin: const EdgeInsets.only(top: 22),
                                controller: _controller,
                                hint: '98765 43210',
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.done,
                                inputFormatters: [_PhoneFormatter()],
                                prefix: _CountryCode(
                                  value: s.countryCode,
                                  onChanged: s.setCountryCode,
                                ),
                                onChanged: (v) {
                                  s.setPhone(v);
                                  s.clearSendError();
                                  if (_error != null) {
                                    setState(() => _error = null);
                                  }
                                },
                                onSubmitted: (_) => _continue(),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(top: 14),
                                child: Row(
                                  children: [
                                    Icon(LucideIcons.shield300,
                                        size: 16, color: PbColors.muted),
                                    const SizedBox(width: 7),
                                    Text(
                                      'Your number is safe with Powerbunk.',
                                      style: PbText.privacy,
                                    ),
                                  ],
                                ),
                              ),
                              AnimatedSize(
                                duration: PbMotion.card,
                                curve: PbMotion.curve,
                                alignment: Alignment.topLeft,
                                child: _error == null
                                    ? const SizedBox(width: double.infinity)
                                    : Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Text(_error!,
                                      style: PbText.message),
                                ),
                              ),
                              const SizedBox(height: 18),
                              PbButton(
                                label: 'Continue',
                                loading: _saving,
                                onPressed: s.isPhoneValid ? _continue : null,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        ),
      ),
    );
  }
}

/// "+91" selector with a divider on its right edge.
class _CountryCode extends StatelessWidget {
  const _CountryCode({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Country code',
      initialValue: value,
      onSelected: onChanged,
      color: PbColors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: PbColors.line),
      ),
      itemBuilder: (_) => OnboardingState.countryCodes
          .map((c) => PopupMenuItem<String>(
        value: c,
        child: Text(c, style: PbText.input),
      ))
          .toList(),
      child: Container(
        height: 28,
        padding: const EdgeInsets.only(right: 10),
        decoration: BoxDecoration(
          border: Border(
            right: BorderSide(color: PbColors.line, width: 1),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(value, style: PbText.input),
            const SizedBox(width: 4),
            Icon(LucideIcons.chevronDown300,
                size: 16, color: PbColors.muted),
          ],
        ),
      ),
    );
  }
}

/// Keeps only digits, max 10, and inserts the space: "98765 43210".
class _PhoneFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue,
      TextEditingValue newValue,
      ) {
    String d = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (d.length > 10) d = d.substring(0, 10);
    final String t = OnboardingState.formatPhone(d);
    return TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: t.length),
    );
  }
}