import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/app_user.dart';
import 'package:powerbunkhost/services/otp_service.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/widgets/otp_field.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/terms_note.dart';
import 'package:provider/provider.dart';

/// Browsing needs no account. Hosting, charging requests and vehicles do:
/// call this first. Returns true when the user has a verified number
/// (already, or just now). [reason] says why we ask, in one short line.
Future<bool> requirePhone(
  BuildContext context, {
  required String reason,
}) async {
  final User? fb = FirebaseAuth.instance.currentUser;
  if (fb == null) return false;
  final UserRepository users = context.read<UserRepository>();
  try {
    final AppUser? u = await users.getUser(fb.uid);
    // With real SMS only a number Firebase has checked counts; numbers typed
    // in during testing have to be verified once.
    final bool verified = !kRealOtp || (fb.phoneNumber ?? '').isNotEmpty;
    if (verified && (u?.phone ?? '').trim().isNotEmpty) return true;
  } catch (e) {
    debugPrint('Phone check failed: $e');
  }
  if (!context.mounted) return false;
  final bool? ok = await Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(
      fullscreenDialog: true,
      builder: (_) => PhoneLoginPage(reason: reason),
    ),
  );
  return ok ?? false;
}

/// Phone number, then a 6-digit code. Pops true once verified and saved.
class PhoneLoginPage extends StatefulWidget {
  const PhoneLoginPage({super.key, required this.reason});

  final String reason;

  @override
  State<PhoneLoginPage> createState() => _PhoneLoginPageState();
}

class _PhoneLoginPageState extends State<PhoneLoginPage> {
  static final RegExp _valid = RegExp(r'^[6-9]\d{9}$');

  final TextEditingController _number = TextEditingController();
  final GlobalKey<OtpFieldState> _otpKey = GlobalKey<OtpFieldState>();

  bool _codeStep = false;
  bool _busy = false;
  bool _badCode = false;
  String? _error;
  int _resendIn = 0;
  Timer? _timer;

  String get _e164 => '+91${_number.text}';
  String get _shown => _number.text.length > 5
      ? '+91 ${_number.text.substring(0, 5)} ${_number.text.substring(5)}'
      : '+91 ${_number.text}';

  @override
  void dispose() {
    _timer?.cancel();
    _number.dispose();
    super.dispose();
  }

  void _countdown() {
    _timer?.cancel();
    setState(() => _resendIn = 30);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _resendIn <= 1) {
        t.cancel();
        if (mounted) setState(() => _resendIn = 0);
        return;
      }
      setState(() => _resendIn--);
    });
  }

  Future<void> _send() async {
    if (_busy || !_valid.hasMatch(_number.text)) return;
    final OtpService otp = context.read<OtpService>();
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await otp.sendOtp(_e164);
      if (!mounted) return;
      // Android can confirm the number without a code: no SMS arrives then.
      if (kRealOtp &&
          FirebaseAuth.instance.currentUser?.phoneNumber == _e164) {
        await _finish(context.read<UserRepository>());
        return;
      }
      setState(() {
        _busy = false;
        _codeStep = true;
        _badCode = false;
      });
      _countdown();
      // Demo service only: fill the code like an SMS autofill would.
      final String? demo = otp.debugAutofillCode;
      if (demo != null) {
        await Future<void>.delayed(const Duration(milliseconds: 700));
        if (!mounted || !_codeStep) return;
        _otpKey.currentState?.setCode(demo);
        _verify(demo);
      }
    } on OtpException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = "Couldn't send the code. Please try again.");
      }
    } finally {
      if (mounted && !_codeStep) setState(() => _busy = false);
    }
  }

  Future<void> _verify(String code) async {
    if (_busy && _codeStep) return;
    final OtpService otp = context.read<OtpService>();
    final UserRepository users = context.read<UserRepository>();
    if (FirebaseAuth.instance.currentUser == null || code.length != 6) return;
    setState(() {
      _busy = true;
      _badCode = false;
      _error = null;
    });
    try {
      final bool ok = await otp.verifyOtp(_e164, code);
      if (!ok) {
        if (mounted) setState(() => _badCode = true);
        return;
      }
      await _finish(users);
    } on OtpException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      debugPrint('Phone sign-in failed: $e');
      if (mounted) {
        setState(() => _error = "Couldn't sign you in. Please try again.");
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Saves the number and closes the page. The account is read here, not
  /// before the code check: a number that already has an account signs in to
  /// it, and that changes the uid.
  Future<void> _finish(UserRepository users) async {
    final User fb = FirebaseAuth.instance.currentUser!;
    await users.ensureUser(fb, phone: _e164);
    await users.setPhone(
      fb.uid,
      _e164,
      verified: kRealOtp,
      acceptedTerms: true,
    );
    // After an account switch AuthGate has already closed this page; a pop
    // would then close the page below it.
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PbColors.sheet,
      appBar: AppBar(
        backgroundColor: PbColors.sheet,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: _codeStep ? 'Change number' : 'Close',
          icon: Icon(
            _codeStep ? LucideIcons.chevronLeft300 : LucideIcons.x300,
            color: PbColors.ink,
          ),
          onPressed: _codeStep
              ? () => setState(() {
                  _codeStep = false;
                  _error = null;
                })
              : () => Navigator.of(context).pop(false),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: _codeStep ? _codeView() : _numberView(),
        ),
      ),
    );
  }

  List<Widget> _numberView() => [
    Text('Sign in with your phone', style: PbText.h1),
    const SizedBox(height: 8),
    Text(widget.reason, style: PbText.body),
    const SizedBox(height: 28),
    Row(
      children: [
        Container(
          height: PbSpace.inputHeight,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: PbColors.white,
            borderRadius: BorderRadius.circular(PbRadii.field),
            border: Border.all(color: PbColors.line),
          ),
          child: Text('+91', style: PbText.input),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: _number,
            autofocus: true,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumberNational],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            style: PbText.input,
            onChanged: (_) => setState(() => _error = null),
            onSubmitted: (_) => _send(),
            decoration: InputDecoration(
              hintText: 'Mobile number',
              filled: true,
              fillColor: PbColors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 20,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PbRadii.field),
                borderSide: BorderSide(
                  color: _error != null ? PbColors.error : PbColors.line,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(PbRadii.field),
                borderSide: BorderSide(color: PbColors.brand, width: 1.5),
              ),
            ),
          ),
        ),
      ],
    ),
    if (_error != null) ...[
      const SizedBox(height: 10),
      Text(_error!, style: PbText.bodySmall.copyWith(color: PbColors.error)),
    ],
    const SizedBox(height: 24),
    PbButton(
      label: 'Send code',
      color: PbColors.brand,
      loading: _busy,
      onPressed: _valid.hasMatch(_number.text) && !_busy ? _send : null,
    ),
    const SizedBox(height: 16),
    const TermsNote(action: 'Send code'),
    const SizedBox(height: 12),
    Text(
      'We only use your number for your account and charging requests.',
      textAlign: TextAlign.center,
      style: PbText.bodySmall,
    ),
  ];

  List<Widget> _codeView() => [
    Text('Enter the code', style: PbText.h1),
    const SizedBox(height: 8),
    Text('Sent to $_shown', style: PbText.body),
    const SizedBox(height: 28),
    OtpField(
      key: _otpKey,
      hasError: _badCode,
      enabled: !_busy,
      onChanged: (_) {
        if (_badCode) setState(() => _badCode = false);
      },
      onCompleted: _verify,
    ),
    const SizedBox(height: 14),
    if (_badCode)
      Text(
        "That code didn't match. Try again.",
        style: PbText.bodySmall.copyWith(color: PbColors.error),
      ),
    if (_error != null)
      Text(_error!, style: PbText.bodySmall.copyWith(color: PbColors.error)),
    const SizedBox(height: 8),
    // A real button with a countdown, not a link. (A1)
    OutlinedButton.icon(
      onPressed: _resendIn > 0 || _busy ? null : _send,
      icon: const Icon(Icons.refresh, size: 18),
      label: Text(
        _resendIn > 0
            ? 'Resend code in 0:${_resendIn.toString().padLeft(2, '0')}'
            : 'Resend code',
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: PbColors.ink,
        minimumSize: const Size.fromHeight(48),
        side: BorderSide(color: PbColors.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    if (_busy)
      Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: PbColors.ink,
              ),
            ),
            const SizedBox(width: 10),
            Text('Checking code…', style: PbText.bodySmall),
          ],
        ),
      ),
  ];
}
