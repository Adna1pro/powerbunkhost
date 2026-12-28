import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/services/auth_service.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/segmented_tabs.dart';
import 'package:provider/provider.dart';
import 'package:powerbunkhost/widgets/pb_glows.dart';

/// The first screen for anyone who is not logged in.
///
/// [secure] = the device is still on the old anonymous test login: the same
/// screen asks them to add Google or an email so they can log in on any phone
/// and keep their chargers.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.secure = false});

  final bool secure;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static final RegExp _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  final TextEditingController _name = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();

  int _tab = 0; // 0 = log in, 1 = create account
  bool _showPw = false;
  bool _googleBusy = false;
  bool _emailBusy = false;
  String? _error;

  bool get _signup => _tab == 1;

  bool get _canSubmit =>
      _emailRe.hasMatch(_email.text.trim()) &&
          _password.text.length >= 6 &&
          (!_signup || _name.text.trim().isNotEmpty);

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _changed(String _) => setState(() => _error = null);

  Future<void> _google() async {
    if (_googleBusy || _emailBusy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _googleBusy = true;
      _error = null;
    });
    try {
      await context.read<AuthService>().signInWithGoogle();
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  Future<void> _submit() async {
    if (!_canSubmit || _googleBusy || _emailBusy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _emailBusy = true;
      _error = null;
    });
    final auth = context.read<AuthService>();
    try {
      if (_signup) {
        await auth.signUpWithEmail(
          name: _name.text.trim(),
          email: _email.text.trim(),
          password: _password.text,
        );
      } else {
        await auth.signInWithEmail(
          email: _email.text.trim(),
          password: _password.text,
        );
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _emailBusy = false);
    }
  }

  Future<void> _forgot() async {
    final String e = _email.text.trim();
    if (!_emailRe.hasMatch(e)) {
      setState(() => _error = 'Type your email above first.');
      return;
    }
    FocusScope.of(context).unfocus();
    try {
      await context.read<AuthService>().sendPasswordReset(e);
      _toast('If an account exists for $e, we sent a reset link.');
    } on AuthException catch (err) {
      if (mounted) setState(() => _error = err.message);
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: PbColors.brand,
          margin: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          content: Text(
            text,
            style: TextStyle(
              fontFamily: PbText.family,
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: PbColors.onBrand,
            ),
          ),
        ),
      );
  }

  InputDecoration _decoration(String hint, {Widget? suffix}) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(PbRadii.field),
      borderSide: BorderSide(color: c, width: w),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: PbText.input.copyWith(
        color: PbColors.muted,
        fontWeight: FontWeight.w500,
      ),
      filled: true,
      fillColor: PbColors.white,
      suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      enabledBorder: border(PbColors.line),
      focusedBorder: border(PbColors.blue, 2),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Read above the Scaffold (inside it the keyboard inset is consumed).
    final bool keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;
    final bool busy = _googleBusy || _emailBusy;

    return Scaffold(
      backgroundColor: PbColors.cream,
      resizeToAvoidBottomInset: true,
        body: PbGlowBackdrop(
          child: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusScope.of(context).unfocus(),
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AnimatedContainer(
                  duration: PbMotion.card,
                  curve: PbMotion.curve,
                  height: keyboardOpen ? 0 : 190,
                  width: double.infinity,
                  child: ClipRect(
                    child: Image.asset(
                      'assets/welcome_illustration.png',
                      fit: BoxFit.contain,
                      alignment: Alignment.bottomCenter,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 16),
                      Text(
                        widget.secure
                            ? 'Secure your account'
                            : 'Welcome to Powerbunk',
                        style: PbText.h1,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.secure
                            ? 'Add Google or an email so you can log in on any '
                            'phone. Your chargers stay safe.'
                            : 'Log in or create your host account.',
                        style: PbText.body,
                      ),
                      const SizedBox(height: 24),

                      _GoogleButton(busy: _googleBusy, onTap: _google),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        child: Row(
                          children: [
                            Expanded(
                                child: Divider(color: PbColors.line, height: 1)),
                            Padding(
                              padding:
                              const EdgeInsets.symmetric(horizontal: 12),
                              child: Text('or use email', style: PbText.privacy),
                            ),
                            Expanded(
                                child: Divider(color: PbColors.line, height: 1)),
                          ],
                        ),
                      ),
                      SegmentedTabs(
                        labels: const ['Log in', 'Create account'],
                        selectedIndex: _tab,
                        onChanged: (i) => setState(() {
                          _tab = i;
                          _error = null;
                        }),
                      ),
                      const SizedBox(height: 16),
                      AnimatedSize(
                        duration: PbMotion.card,
                        curve: PbMotion.curve,
                        alignment: Alignment.topCenter,
                        child: _signup
                            ? Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: TextField(
                            controller: _name,
                            onChanged: _changed,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.name],
                            style: PbText.input,
                            decoration: _decoration('Your full name'),
                          ),
                        )
                            : const SizedBox(width: double.infinity),
                      ),
                      TextField(
                        controller: _email,
                        onChanged: _changed,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        autocorrect: false,
                        enableSuggestions: false,
                        style: PbText.input,
                        decoration: _decoration('you@example.com'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _password,
                        onChanged: _changed,
                        obscureText: !_showPw,
                        keyboardType: TextInputType.visiblePassword,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _submit(),
                        autofillHints: const [AutofillHints.password],
                        autocorrect: false,
                        enableSuggestions: false,
                        style: PbText.input,
                        decoration: _decoration(
                          'Password (at least 6 characters)',
                          suffix: IconButton(
                            icon: Icon(
                              _showPw ? LucideIcons.eyeOff : LucideIcons.eye,
                              size: 20,
                              color: PbColors.muted,
                            ),
                            onPressed: () => setState(() => _showPw = !_showPw),
                          ),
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
                          child: Text(_error!, style: PbText.message),
                        ),
                      ),
                      if (!_signup)
                        Align(
                          alignment: Alignment.centerRight,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: busy ? null : _forgot,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Text('Forgot password?', style: PbText.link),
                            ),
                          ),
                        )
                      else
                        const SizedBox(height: 16),
                      if (widget.secure && !_signup)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            'If this email already has an account, you will '
                                'switch to it.',
                            style: PbText.privacy,
                          ),
                        ),
                      PbButton(
                        label: _signup ? 'Create account' : 'Log in',
                        loading: _emailBusy,
                        onPressed: _canSubmit && !busy ? _submit : null,
                      ),
                    ],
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
}


class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PbColors.brand,
      borderRadius: BorderRadius.circular(PbRadii.button),
      child: InkWell(
        borderRadius: BorderRadius.circular(PbRadii.button),
        onTap: busy ? null : onTap,
        child: SizedBox(
          height: PbSpace.buttonHeight,
          child: Center(
            child: busy
                ? SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: PbColors.onBrand,
              ),
            )
                : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: PbColors.white,
                    shape: BoxShape.circle,
                  ),
                  // Placeholder mark: swap for the official Google "G"
                  // asset before the Play Store release.
                  child: Text(
                    'G',
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: PbColors.blue,
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Continue with Google',
                  style: PbText.button.copyWith(color: PbColors.onBrand),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
