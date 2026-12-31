import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/app_user.dart';
import 'package:powerbunkhost/services/login_store.dart';
import 'package:powerbunkhost/services/otp_service.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/widgets/otp_field.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_wordmark.dart';
import 'package:powerbunkhost/widgets/terms_note.dart';
import 'package:provider/provider.dart';

/// Everybody signs in with a number when the app starts. Hosting, charging
/// requests and vehicles still make sure of it: call this first. Returns true when the user has a verified number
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
    // Unless this is the demo, only a number on the login counts; numbers
    // typed in during testing have to be verified once.
    final bool verified = !kPhoneOnLogin || (fb.phoneNumber ?? '').isNotEmpty;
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
///
/// With [onDone] it is the login page after the splash instead: it has the
/// logo, can't be closed, and calls [onDone] once signed in. [onUseAnother]
/// is for somebody with an older login that has no number yet.
class PhoneLoginPage extends StatefulWidget {
  const PhoneLoginPage({
    super.key,
    required this.reason,
    this.onDone,
    this.onUseAnother,
  });

  final String reason;
  final VoidCallback? onDone;
  final VoidCallback? onUseAnother;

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
  String? _sentTo; // the number the last code went to
  String? _checked; // this number's code was right, only saving is left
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
    final String phone = _e164;
    FocusScope.of(context).unfocus();
    // Went back and changed nothing: the code from a moment ago still counts.
    if (_sentTo == phone && _resendIn > 0 && otp.debugAutofillCode == null) {
      setState(() => _codeStep = true);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await otp.sendOtp(phone);
      if (!mounted) return;
      // Android can confirm the number without a code: no SMS arrives then.
      if (kRealOtp && FirebaseAuth.instance.currentUser?.phoneNumber == phone) {
        await _finish(context.read<UserRepository>(), phone);
        return;
      }
      setState(() {
        _busy = false;
        _codeStep = true;
        _sentTo = phone;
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
      _failed(e.message);
    } catch (_) {
      _failed("Couldn't send the code. Please try again.");
    }
  }

  void _failed(String message) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = message;
    });
  }

  Future<void> _verify(String code) async {
    if (_busy && _codeStep) return;
    final OtpService otp = context.read<OtpService>();
    final String phone = _e164; // the field can change while we wait
    final UserRepository users = context.read<UserRepository>();
    if (FirebaseAuth.instance.currentUser == null || code.length != 6) return;
    setState(() {
      _busy = true;
      _badCode = false;
      _error = null;
    });
    try {
      if (_checked != phone) {
        if (!await otp.verifyOtp(phone, code)) {
          if (mounted) setState(() => _badCode = true);
          return;
        }
        _checked = phone;
      }
      await _finish(users, phone);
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
  Future<void> _finish(UserRepository users, String phone) async {
    final User fb = FirebaseAuth.instance.currentUser!;
    await users.ensureUser(fb, phone: phone);
    await users.setPhone(
      fb.uid,
      phone,
      verified: kPhoneOnLogin,
      acceptedTerms: true,
    );
    await const LoginStore().signedIn(fb.uid);
    if (widget.onDone != null) {
      if (mounted) widget.onDone!();
      return;
    }
    // After an account switch AuthGate has already closed this page; a pop
    // would then close the page below it.
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool first = widget.onDone != null;
    final bool logo = first && !_codeStep;
    return PopScope(
      canPop: !_codeStep,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _changeNumber();
      },
      child: Scaffold(
        backgroundColor: PbColors.sheet,
        appBar: AppBar(
          backgroundColor: PbColors.sheet,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          automaticallyImplyLeading: false,
          titleSpacing: logo ? PbSpace.screenH : null,
          title: logo
              ? PbWordmark(height: PbWordmark.barHeight, color: PbColors.ink)
              : null,
          leading: logo
              ? null
              : IconButton(
                  tooltip: _codeStep ? 'Change number' : 'Close',
                  icon: Icon(
                    _codeStep ? LucideIcons.chevronLeft300 : LucideIcons.x300,
                    color: PbColors.ink,
                  ),
                  onPressed: _codeStep
                      ? _changeNumber
                      : () => Navigator.of(context).pop(false),
                ),
          actions: [
            if (logo && widget.onUseAnother != null)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: TextButton(
                  onPressed: _busy ? null : widget.onUseAnother,
                  style: TextButton.styleFrom(
                    foregroundColor: PbColors.ink,
                    minimumSize: const Size(48, 48),
                    textStyle: PbText.link.copyWith(
                      decoration: TextDecoration.none,
                    ),
                  ),
                  child: const Text('Use another account'),
                ),
              ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: EdgeInsets.fromLTRB(24, first ? 32 : 8, 24, 24),
            children: _codeStep ? _codeView() : _numberView(),
          ),
        ),
      ),
    );
  }

  void _changeNumber() => setState(() {
    _codeStep = false;
    _busy = false;
    _error = null;
  });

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
            autofocus: widget.onDone == null, // the logo first, no keyboard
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
              hintStyle: PbText.input.copyWith(
                color: PbColors.muted,
                fontWeight: FontWeight.w400,
              ),
              filled: true,
              fillColor: PbColors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 17, // as tall as the +91 box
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
    if (context.read<OtpService>().testNote case final String note) ...[
      Text(note, style: PbText.bodySmall),
      const SizedBox(height: 8),
    ],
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
