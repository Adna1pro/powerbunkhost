import 'dart:async';
import 'package:powerbunkhost/services/support_launcher.dart';
import 'package:powerbunkhost/state/onboarding_state.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/widgets/theme_picker.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/services/account_service.dart';
import 'package:powerbunkhost/services/charger_repository.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_confirm_dialog.dart';
import 'package:powerbunkhost/widgets/pb_header.dart';
import 'package:powerbunkhost/widgets/about_sheet.dart';
import 'package:powerbunkhost/services/auth_service.dart';
import 'package:powerbunkhost/screens/phone_login_page.dart';
import 'package:powerbunkhost/screens/vehicles_screen.dart';
import 'package:powerbunkhost/screens/request_screens.dart';
import 'package:powerbunkhost/screens/green_impact_screen.dart';
import 'package:provider/provider.dart';

/// Every account now has a Google or email login, so a host can log out and
/// log back in on any phone and get the same account and chargers.
const bool kShowLogout = true;

/// Opens the profile with the same slide + fade as the rest of the app.
Future<void> openProfile(BuildContext context) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      transitionDuration: PbMotion.screen,
      reverseTransitionDuration: PbMotion.screen,
      pageBuilder: (_, __, ___) => const ProfileScreen(),
      transitionsBuilder: (_, animation, __, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: PbMotion.curve,
          reverseCurve: PbMotion.curve.flipped,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.12, 0),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

enum _Save { idle, saving, saved, error }

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final String _uid;
  late final UserRepository _users;

  final TextEditingController _name = TextEditingController();
  final TextEditingController _email = TextEditingController();
  final FocusNode _emailFocus = FocusNode();

  bool _loaded = false;
  bool _accountBusy = false; // logging out or deleting
  bool _leaving = false; // account is going away: stop auto-saving
  String _phone = '';
  String? _photoUrl;

  // What is stored in Firestore right now.
  String _savedName = '';
  String _savedEmail = '';
  String? _savedPhoto;

  _Save _status = _Save.idle;
  Timer? _debounce;

  static final RegExp _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  bool _emailOk(String e) => _emailRe.hasMatch(e);

  @override
  void initState() {
    super.initState();
    _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    _users = context.read<UserRepository>();
    _emailFocus.addListener(() {
      if (mounted) setState(() {}); // shows or hides the email error
    });
    _load();
  }

  Future<void> _load() async {
    try {
      if (_uid.isNotEmpty) {
        final u = await _users.getUser(_uid);
        if (!mounted) return;
        _setText(_name, u?.name ?? '');
        _setText(_email, u?.email ?? '');
        _savedName = (u?.name ?? '').trim();
        _savedEmail = (u?.email ?? '').trim();
        _photoUrl = u?.photoUrl;
        _savedPhoto = _photoUrl;
        _phone =
            u?.phone ?? FirebaseAuth.instance.currentUser?.phoneNumber ?? '';
      }
    } catch (e) {
      debugPrint('Loading profile failed: $e');
    }
    if (mounted) setState(() => _loaded = true);
  }

  void _setText(TextEditingController c, String text) {
    c.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _onChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), _save);
  }

  /// Saves whatever changed. Safe to call any time, also while closing.
  Future<void> _save() async {
    _debounce?.cancel();
    if (!_loaded || _uid.isEmpty || _leaving) return;

    // Read everything first (the screen may be closing).
    final String name = _name.text.trim();
    final String typed = _email.text.trim();
    // An email that isn't valid yet is not saved; the old one is kept.
    final String email = (typed.isEmpty || _emailOk(typed))
        ? typed
        : _savedEmail;
    final String? photo = _photoUrl;
    final bool photoChanged = photo != _savedPhoto;

    if (name == _savedName && email == _savedEmail && !photoChanged) return;

    if (mounted) setState(() => _status = _Save.saving);
    try {
      await _users.updateProfile(
        _uid,
        name: name,
        email: email,
        photoUrl: photo,
        setPhoto: photoChanged,
      );
      _savedName = name;
      _savedEmail = email;
      _savedPhoto = photo;
      if (mounted) setState(() => _status = _Save.saved);
    } catch (e) {
      debugPrint('Saving profile failed: $e');
      if (mounted) setState(() => _status = _Save.error);
    }
  }

  AccountService get _account => AccountService(
    users: _users,
    chargers: context.read<ChargerRepository>(),
  );

  /// Back to the root route; OnboardingState (listening to FirebaseAuth)
  /// has already moved the app to the phone screen.
  void _closeToRoot() {
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  /// Guest = silent anonymous login. Signed in = a verified phone, or Google.
  bool get _anon => FirebaseAuth.instance.currentUser?.isAnonymous ?? true;
  bool get _signedIn => _phone.trim().isNotEmpty || !_anon;

  Future<void> _reload() async {
    if (!mounted) return;
    setState(() => _loaded = false);
    await _load();
  }

  Future<void> _signInPhone() async {
    final bool ok = await requirePhone(
      context,
      reason: 'Sign in to save your vehicles, request chargers and host.',
    );
    if (ok) await _reload();
  }

  /// Links Google to this account (keeps everything), or signs in to an
  /// existing Google account (AuthGate then reloads the app for it).
  Future<void> _google() async {
    if (_accountBusy) return;
    setState(() => _accountBusy = true);
    try {
      final bool ok = await context.read<AuthService>().signInWithGoogle();
      if (ok) await _reload();
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _accountBusy = false);
    }
  }

  void _openHost() {
    final OnboardingState s = context.read<OnboardingState>();
    Navigator.of(context).popUntil((r) => r.isFirst);
    s.setTab(HomeTab.host);
  }

  Future<void> _becomeHost() async {
    final bool ok = await requirePhone(
      context,
      reason:
          'To host a charger, verify your mobile number. '
          'Drivers and our team use it to reach you.',
    );
    if (!ok || !mounted) return;
    final OnboardingState s = context.read<OnboardingState>();
    Navigator.of(context).popUntil((r) => r.isFirst);
    s.startAddCharger();
  }

  Future<void> _logOut() async {
    if (_accountBusy) return;
    FocusScope.of(context).unfocus();
    final bool ok = await showPbConfirm(
      context,
      title: 'Log out?',
      message:
          'You can log back in on any phone with the same Google '
          'account or email. Your chargers stay saved.',
      confirmLabel: 'Log out',
    );
    if (!ok || !mounted) return;
    setState(() => _accountBusy = true);
    try {
      await _save(); // keep the last edit
      _leaving = true;
      await _account.logOut();
      _closeToRoot();
    } catch (e) {
      debugPrint('Log out failed: $e');
      if (!mounted) return;
      setState(() {
        _accountBusy = false;
        _leaving = false;
      });
      _toast("Couldn't log out. Please try again.");
    }
  }

  Future<void> _deleteAccount() async {
    if (_accountBusy) return;
    FocusScope.of(context).unfocus();
    final bool ok = await showPbConfirm(
      context,
      title: 'Delete your account?',
      message:
          'This permanently deletes your profile, chargers, vehicles, '
          'saved chargers, logged charges and notifications. '
          "Google users confirm with Google first. This can't be undone.",
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    _debounce?.cancel();
    setState(() {
      _accountBusy = true;
      _leaving = true;
    });
    try {
      final DeleteResult r = await _account.deleteAccount();
      if (r == DeleteResult.cancelled) {
        if (!mounted) return;
        setState(() {
          _accountBusy = false;
          _leaving = false;
        });
        _toast('Nothing was deleted.');
        return;
      }
      if (r == DeleteResult.loginKept && mounted) {
        _toast(
          'Your data is deleted. To remove the login too, sign in again '
          'and tap Delete account once more.',
        );
      }
      _closeToRoot();
    } catch (e) {
      debugPrint('Deleting the account failed: $e');
      if (!mounted) return;
      setState(() {
        _accountBusy = false;
        _leaving = false;
      });
      _toast(
        "Couldn't delete your account. Check your connection and "
        'try again.',
      );
    }
  }

  /// The number is stored as typed (no SMS verification yet).
  Future<void> _editPhone() async {
    final String cc = const [
      '+91',
      '+971',
      '+65',
      '+44',
    ].firstWhere((c) => _phone.startsWith(c), orElse: () => '+91');
    final String current = _phone.startsWith(cc)
        ? _phone.substring(cc.length)
        : '';
    final String? digits = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PbColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PbRadii.sheetTop),
        ),
      ),
      builder: (_) => _PhoneSheet(initial: current, countryCode: cc),
    );
    if (digits == null || !mounted) return;
    final String full = '$cc$digits';
    if (full == _phone) return;
    try {
      await _users.setPhone(_uid, full);
      if (!mounted) return;
      setState(() {
        _phone = full;
        _status = _Save.saved;
      });
    } catch (e) {
      debugPrint('Saving the phone number failed: $e');
      if (mounted) _toast("Couldn't save your number. Please try again.");
    }
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: PbColors.brand,
          margin: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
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

  @override
  void dispose() {
    _save(); // closing the screen still saves the last edit
    _debounce?.cancel();
    _name.dispose();
    _email.dispose();
    _emailFocus.dispose();
    super.dispose();
  }

  String get _phoneShown {
    final p = _phone;
    if (p.startsWith('+91') && p.length == 13) {
      return '+91 ${p.substring(3, 8)} ${p.substring(8)}';
    }
    return p;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PbColors.cream,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: PbHeader(
                onBack: () => Navigator.of(context).maybePop(),
                center: Text('Profile', style: PbText.cardTitle),
              ),
            ),
            Expanded(
              child: !_loaded
                  ? Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: PbColors.indigo,
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ...(_signedIn ? _accountView() : _guestView()),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// No account yet: the map works without one; sign in only to do more.
  List<Widget> _guestView() => [
    const SizedBox(height: 8),
    Text('Hi there', style: PbText.h1),
    const SizedBox(height: 6),
    Text(
      'Find chargers, search places and get directions without an '
      'account. Sign in to save vehicles, request chargers and host.',
      style: PbText.body,
    ),
    const SizedBox(height: 24),
    PbButton(
      label: 'Continue with phone',
      icon: LucideIcons.smartphone,
      color: PbColors.brand,
      onPressed: _accountBusy ? null : _signInPhone,
    ),
    const SizedBox(height: 12),
    _ActionButton(
      label: 'Continue with Google',
      icon: LucideIcons.logIn,
      busy: _accountBusy,
      onTap: _google,
    ),
    const SizedBox(height: 32),
    const _Section('Hosting'),
    _RowButton(
      icon: LucideIcons.plugZap,
      label: 'Become a host',
      detail: 'List your charger and earn',
      onTap: _becomeHost,
    ),
    const SizedBox(height: 28),
    const _Section('Preferences'),
    const _Label('Appearance'),
    const ThemePicker(),
    const SizedBox(height: 28),
    const _Section('Help'),
    _SupportRow(onTap: () => SupportLauncher.open?.call()),
    const SizedBox(height: 12),
    _RowButton(
      icon: LucideIcons.info,
      label: 'About Powerbunk',
      onTap: () => showAboutSheet(context),
    ),
  ];

  List<Widget> _accountView() {
    final String email = _savedEmail.isNotEmpty
        ? _savedEmail
        : (FirebaseAuth.instance.currentUser?.email ?? '');
    return [
      Center(
        child: ListenableBuilder(
          listenable: _name,
          builder: (_, __) => _Avatar(photoUrl: _photoUrl, name: _name.text),
        ),
      ),
      const SizedBox(height: 28),
      const _Section('Account'),
      const _Label('Phone number'),
      _phone.trim().isEmpty
          ? _PhoneTile(text: 'Add your number', onEdit: _signInPhone)
          : _PhoneTile(text: _phoneShown, onEdit: _editPhone),
      const SizedBox(height: 20),
      const _Label('Name'),
      TextField(
        controller: _name,
        onChanged: _onChanged,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.name],
        maxLength: 50,
        style: PbText.input,
        decoration: _decoration('Your full name'),
      ),
      const SizedBox(height: 20),
      if (_anon) ...[
        const _Label('Google account'),
        _ActionButton(
          label: 'Link Google account',
          icon: LucideIcons.logIn,
          busy: _accountBusy,
          onTap: _google,
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Link it to sign in on a new phone and keep your chargers.',
            style: PbText.bodySmall,
          ),
        ),
      ] else ...[
        const _Label('Email (your login)'),
        _PhoneTile(text: email.isEmpty ? '-' : email),
      ],
      const SizedBox(height: 24),
      _SaveStatus(status: _status),
      const SizedBox(height: 28),
      const _Section('Driving'),
      _RowButton(
        icon: LucideIcons.car,
        label: 'My vehicles',
        detail: 'The map shows chargers that fit',
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const VehiclesScreen())),
      ),
      const SizedBox(height: 12),
      _RowButton(
        icon: LucideIcons.history,
        label: 'Charging requests',
        detail: 'Sent to Powerbunk hosts',
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const MyRequestsScreen()),
        ),
      ),
      const SizedBox(height: 12),
      _RowButton(
        icon: LucideIcons.leaf,
        iconColor: kLeafGreen,
        label: 'Green impact',
        detail: 'Money and CO₂ saved vs petrol',
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const GreenImpactScreen()),
        ),
      ),
      const SizedBox(height: 28),
      const _Section('Hosting'),
      _RowButton(
        icon: LucideIcons.plugZap,
        label: 'Host dashboard',
        detail: 'Chargers, requests and earnings',
        onTap: _openHost,
      ),
      const SizedBox(height: 28),
      const _Section('Preferences'),
      const _Label('Appearance'),
      const ThemePicker(),
      const SizedBox(height: 20),
      const _Label('Open the app on'),
      const _DefaultTabPicker(),
      const SizedBox(height: 28),
      const _Section('Help'),
      _SupportRow(onTap: () => SupportLauncher.open?.call()),
      const SizedBox(height: 12),
      _RowButton(
        icon: LucideIcons.info,
        label: 'About Powerbunk',
        onTap: () => showAboutSheet(context),
      ),
      const SizedBox(height: 36),
      // A phone-only account cannot sign back in after logging out (the
      // code check is a demo), so Log out appears once Google is linked.
      if (kShowLogout && !_anon) ...[
        _ActionButton(
          label: 'Log out',
          icon: LucideIcons.logOut,
          busy: _accountBusy,
          onTap: _logOut,
        ),
        const SizedBox(height: 12),
      ],
      _ActionButton(
        label: 'Delete account',
        icon: LucideIcons.trash2,
        danger: true,
        busy: _accountBusy,
        onTap: _deleteAccount,
      ),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(
          'Deleting your account permanently removes your profile and chargers.',
          style: PbText.bodySmall,
        ),
      ),
    ];
  }

  InputDecoration _decoration(String hint, {bool error = false}) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(PbRadii.field),
      borderSide: BorderSide(color: c, width: w),
    );
    return InputDecoration(
      counterText: '',
      hintText: hint,
      hintStyle: PbText.input.copyWith(
        color: PbColors.muted,
        fontWeight: FontWeight.w500,
      ),
      filled: true,
      fillColor: PbColors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      enabledBorder: border(error ? PbColors.error : PbColors.line),
      focusedBorder: border(PbColors.blue, 2),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: PbText.family,
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: PbColors.indigo,
        ),
      ),
    );
  }
}

class _PhoneTile extends StatelessWidget {
  const _PhoneTile({required this.text, this.onEdit});

  final String text;

  /// When set, the lock icon is replaced by an "Edit" link.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: PbSpace.inputHeight,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(PbRadii.field),
        border: Border.all(color: PbColors.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: PbText.input.copyWith(color: PbColors.muted),
            ),
          ),
          if (onEdit == null)
            Icon(LucideIcons.lock, size: 18, color: PbColors.muted)
          else
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onEdit,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Text('Edit', style: PbText.link),
              ),
            ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.photoUrl, required this.name});

  final String? photoUrl;
  final String name;

  @override
  Widget build(BuildContext context) {
    final String t = name.trim();
    final Widget fallback = Center(
      child: t.isEmpty
          ? Icon(LucideIcons.user, size: 38, color: PbColors.indigo)
          : Text(
              t.characters.first.toUpperCase(),
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 38,
                fontWeight: FontWeight.w800,
                color: PbColors.indigo,
              ),
            ),
    );

    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        color: PbColors.backdrop,
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      child: (photoUrl == null || photoUrl!.isEmpty)
          ? fallback
          : Image.network(
              photoUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => fallback,
            ),
    );
  }
}

/// Outlined full-width button for Log out / Delete account.
class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.danger = false,
    this.busy = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool danger;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final Color c = danger ? PbColors.error : PbColors.indigo;
    return Material(
      color: PbColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PbRadii.button),
        side: danger ? BorderSide.none : BorderSide(color: PbColors.line),
      ),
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
                      color: c,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 19, color: c),
                      const SizedBox(width: 10),
                      Text(label, style: PbText.button.copyWith(color: c)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _SaveStatus extends StatelessWidget {
  const _SaveStatus({required this.status});

  final _Save status;

  @override
  Widget build(BuildContext context) {
    late final Widget child;
    switch (status) {
      case _Save.idle:
        child = const SizedBox(key: ValueKey('idle'), height: 20);
      case _Save.saving:
        child = Row(
          key: const ValueKey('saving'),
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: PbColors.muted,
              ),
            ),
            const SizedBox(width: 8),
            Text('Saving…', style: PbText.bodySmall),
          ],
        );
      case _Save.saved:
        child = Row(
          key: const ValueKey('saved'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.check, size: 16, color: PbColors.blue),
            const SizedBox(width: 6),
            Text('All changes saved', style: PbText.bodySmall),
          ],
        );
      case _Save.error:
        child = Text(
          "Couldn't save. Check your connection and try again.",
          key: const ValueKey('error'),
          style: PbText.message,
        );
    }
    return Center(
      child: AnimatedSwitcher(duration: PbMotion.quick, child: child),
    );
  }
}

/// Bottom sheet to change the mobile number.
class _PhoneSheet extends StatefulWidget {
  const _PhoneSheet({required this.initial, required this.countryCode});

  final String initial;
  final String countryCode;

  @override
  State<_PhoneSheet> createState() => _PhoneSheetState();
}

class _PhoneSheetState extends State<_PhoneSheet> {
  late final TextEditingController _ctl = TextEditingController(
    text: widget.initial,
  );

  bool get _valid => RegExp(r'^[6-9]\d{9}$').hasMatch(_ctl.text);

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double kb = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: kb),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 26, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Mobile number', style: PbText.h1.copyWith(fontSize: 26)),
              const SizedBox(height: 8),
              Text(
                'We use it to contact you about your chargers.',
                style: PbText.body,
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _ctl,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) {
                  if (_valid) Navigator.of(context).pop(_ctl.text);
                },
                style: PbText.input,
                decoration: InputDecoration(
                  prefixText: '${widget.countryCode}  ',
                  prefixStyle: PbText.input,
                  hintText: '98765 43210',
                  hintStyle: PbText.input.copyWith(
                    color: PbColors.muted,
                    fontWeight: FontWeight.w500,
                  ),
                  filled: true,
                  fillColor: PbColors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 20,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(PbRadii.field),
                    borderSide: BorderSide(color: PbColors.line),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(PbRadii.field),
                    borderSide: BorderSide(
                      color: PbColors.blue,
                      width: 2,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              PbButton(
                label: 'Save',
                onPressed: _valid
                    ? () => Navigator.of(context).pop(_ctl.text)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two pills: which tab the app opens on.
class _DefaultTabPicker extends StatelessWidget {
  const _DefaultTabPicker();

  @override
  Widget build(BuildContext context) {
    final HomeTab current = context.select<OnboardingState, HomeTab>(
      (s) => s.defaultTab,
    );

    Widget pill(HomeTab t, String label, IconData icon) {
      final bool on = t == current;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => context.read<OnboardingState>().setDefaultTab(t),
          child: AnimatedContainer(
            duration: PbMotion.quick,
            height: 52,
            decoration: BoxDecoration(
              color: on ? PbColors.brand : PbColors.white,
              borderRadius: BorderRadius.circular(PbRadii.chip),
              border: Border.all(color: on ? PbColors.brand : PbColors.line),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: on ? PbColors.onBrand : PbColors.ink),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: on ? PbColors.onBrand : PbColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        pill(HomeTab.charge, 'Map', LucideIcons.map),
        const SizedBox(width: 12),
        pill(HomeTab.host, 'Host', LucideIcons.plugZap),
      ],
    );
  }
}

/// "Support" row: same outline as the other rows, opens the Support page.
class _SupportRow extends StatelessWidget {
  const _SupportRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PbColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PbRadii.field),
        side: BorderSide(color: PbColors.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(PbRadii.field),
        onTap: onTap,
        child: SizedBox(
          height: PbSpace.inputHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                Icon(LucideIcons.phone, size: 20, color: PbColors.ink),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Support',
                    style: PbText.input.copyWith(color: PbColors.ink),
                  ),
                ),
                Icon(
                  LucideIcons.chevronRight,
                  size: 20,
                  color: PbColors.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small grey group heading, e.g. "ACCOUNT".
class _Section extends StatelessWidget {
  const _Section(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 12),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontFamily: PbText.family,
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
          color: PbColors.muted,
        ),
      ),
    );
  }
}

/// Outlined row with an icon, a label, an optional grey detail and a chevron.
class _RowButton extends StatelessWidget {
  const _RowButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.detail,
    this.iconColor,
  });

  final IconData icon;
  final Color? iconColor;
  final String label;
  final String? detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PbColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PbRadii.field),
        side: BorderSide(color: PbColors.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(PbRadii.field),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: PbSpace.inputHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              children: [
                Icon(icon, size: 20, color: iconColor ?? PbColors.ink),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: PbText.input.copyWith(color: PbColors.ink),
                      ),
                      if (detail != null)
                        Text(detail!, style: PbText.bodySmall),
                    ],
                  ),
                ),
                Icon(
                  LucideIcons.chevronRight,
                  size: 20,
                  color: PbColors.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
