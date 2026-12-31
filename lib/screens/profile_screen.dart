import 'dart:async';
import 'package:powerbunkhost/services/otp_service.dart';
import 'package:powerbunkhost/services/support_launcher.dart';
import 'package:powerbunkhost/state/onboarding_state.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/widgets/theme_picker.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/tour/tour_store.dart';
import 'package:powerbunkhost/services/account_service.dart';
import 'package:powerbunkhost/services/charger_repository.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_confirm_dialog.dart';
import 'package:powerbunkhost/widgets/pb_header.dart';
import 'package:powerbunkhost/widgets/about_sheet.dart';
import 'package:powerbunkhost/services/auth_service.dart';
import 'package:powerbunkhost/screens/blocked_screen.dart';
import 'package:powerbunkhost/screens/phone_login_page.dart';
import 'package:powerbunkhost/screens/vehicles_screen.dart';
import 'package:powerbunkhost/screens/request_screens.dart';
import 'package:powerbunkhost/screens/green_impact_screen.dart';
import 'package:provider/provider.dart';
import 'package:powerbunkhost/widgets/pb_motion.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';
import 'package:powerbunkhost/widgets/pb_slide_tabs.dart';
import 'package:powerbunkhost/widgets/pb_tap_card.dart';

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

  /// Back to the root route: the map or the Host side.
  void _closeToRoot() {
    if (!mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  /// Guest = silent anonymous login. Signed in = a verified phone, or Google.
  bool get _anon => FirebaseAuth.instance.currentUser?.isAnonymous ?? true;
  /// Null = Google isn't linked. Signing in with a number alone leaves it so.
  String? get _googleEmail {
    for (final UserInfo p
        in FirebaseAuth.instance.currentUser?.providerData ?? <UserInfo>[]) {
      if (p.providerId == GoogleAuthProvider.PROVIDER_ID) return p.email ?? '';
    }
    return null;
  }

  bool get _phoneVerified =>
      (FirebaseAuth.instance.currentUser?.phoneNumber ?? '').isNotEmpty;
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

  /// Driver / Host: that side opens straight away, and next time too.
  Future<void> _switchSide(HomeTab side) async {
    final OnboardingState s = context.read<OnboardingState>();
    if (s.tab == side) {
      s.switchTo(side); // already there: only remember it
      return;
    }
    s.switchTo(side);
    // Let the thumb finish sliding, then show the side that was picked.
    if (!pbReduceMotion(context)) {
      await Future<void>.delayed(const Duration(milliseconds: 260));
    }
    _closeToRoot();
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
          kPhoneOnLogin
          ? 'You can log back in on any phone with the same number. '
                'Your chargers stay saved.'
          : 'Test version: to come back, enter a number and then link the '
                'same Google account in Profile. Your chargers stay saved.',
      confirmLabel: 'Log out',
    );
    if (!ok || !mounted) return;
    final OnboardingState nav = context.read<OnboardingState>();
    setState(() => _accountBusy = true);
    try {
      await _save(); // keep the last edit
      _leaving = true;
      await _account.logOut();
      nav.setTab(HomeTab.charge); // before this page slides away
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
          'saved chargers, logged charges, reports and notifications. Your '
          'name and number are removed from past charging requests. '
          "Google users confirm with Google first. This can't be undone.",
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    final OnboardingState nav = context.read<OnboardingState>();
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
      nav.setTab(HomeTab.charge);
      _closeToRoot();
    } on DeleteIncomplete {
      // The chargers may be gone already: an empty Host side helps nobody.
      nav.switchTo(HomeTab.charge);
      if (!mounted) return;
      _toast(
        "Your account isn't fully deleted yet. Check your connection, then "
        'tap Delete account in Profile again.',
      );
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
      icon: LucideIcons.smartphone300,
      color: PbColors.brand,
      onPressed: _accountBusy ? null : _signInPhone,
    ),
    const SizedBox(height: 12),
    _ActionButton(
      label: 'Continue with Google',
      icon: LucideIcons.logIn300,
      busy: _accountBusy,
      onTap: _google,
    ),
    const SizedBox(height: 32),
    const _Section('Hosting'),
    PbMenuCard(
      icon: LucideIcons.plugZap300,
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
    _tutorialCard(),
    const SizedBox(height: 12),
    PbMenuCard(
        icon: LucideIcons.phone300,
        label: 'Support',
        onTap: () => SupportLauncher.open?.call(),
      ),
    const SizedBox(height: 12),
    PbMenuCard(
      icon: LucideIcons.info300,
      label: 'About Powerbunk',
      onTap: () => showAboutSheet(context),
    ),
  ];

  Widget _tutorialCard() => PbMenuCard(
    icon: LucideIcons.circleQuestionMark300,
    label: 'App tutorial',
    detail: 'See how Powerbunk works',
    onTap: _tutorial,
  );

  /// Back to the map or the Host side, and its tips once more.
  Future<void> _tutorial() async {
    final bool host = context.read<OnboardingState>().tab == HomeTab.host;
    _closeToRoot();
    // This page slides away first, so the tips land on a still screen.
    await Future<void>.delayed(PbMotion.screen);
    (host ? TourLauncher.host : TourLauncher.driver)?.call();
  }

  List<Widget> _accountView() {
    final String email = _savedEmail.isNotEmpty
        ? _savedEmail
        : (FirebaseAuth.instance.currentUser?.email ?? _googleEmail ?? '');
    return [
      Center(
        child: ListenableBuilder(
          listenable: _name,
          builder: (_, __) => _Avatar(photoUrl: _photoUrl, name: _name.text),
        ),
      ),
      const SizedBox(height: 24),
      SideSwitch(onChanged: _switchSide),
      const SizedBox(height: 28),
      const _Section('Account'),
      const _Label('Phone number'),
      _phone.trim().isEmpty
          ? _PhoneTile(text: 'Add your number', onEdit: _signInPhone)
          : _PhoneTile(
              text: _phoneShown,
              // A number checked by SMS is the login, so it can't be typed
              // over. One typed in during testing can still be verified.
              onEdit: !kPhoneOnLogin
                  ? _editPhone
                  : _phoneVerified
                  ? null
                  : _signInPhone,
            ),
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
      if (_anon || (email.isEmpty && _googleEmail == null)) ...[
        const _Label('Google account'),
        _ActionButton(
          label: 'Link Google account',
          icon: LucideIcons.logIn300,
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
      PbMenuCard(
        icon: LucideIcons.car300,
        label: 'My vehicles',
        detail: 'The map shows chargers that fit',
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const VehiclesScreen())),
      ),
      const SizedBox(height: 12),
      PbMenuCard(
        icon: LucideIcons.history300,
        label: 'Charging requests',
        detail: 'Sent to Powerbunk hosts',
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const MyRequestsScreen()),
        ),
      ),
      const SizedBox(height: 12),
      PbMenuCard(
        icon: LucideIcons.leaf300,
        label: 'Green impact',
        detail: 'Money and CO₂ saved vs petrol',
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const GreenImpactScreen()),
        ),
      ),
      const SizedBox(height: 28),
      const _Section('Preferences'),
      const _Label('Appearance'),
      const ThemePicker(),
      const SizedBox(height: 12),
      PbMenuCard(
        icon: LucideIcons.userX300,
        label: 'Blocked people',
        detail: "They can't send you requests",
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const BlockedScreen()),
        ),
      ),
      const SizedBox(height: 28),
      const _Section('Help'),
      _tutorialCard(),
      const SizedBox(height: 12),
      PbMenuCard(
        icon: LucideIcons.phone300,
        label: 'Support',
        onTap: () => SupportLauncher.open?.call(),
      ),
      const SizedBox(height: 12),
      PbMenuCard(
        icon: LucideIcons.info300,
        label: 'About Powerbunk',
        onTap: () => showAboutSheet(context),
      ),
      const SizedBox(height: 36),
      // A demo phone login (no real SMS) cannot sign back in after logging
      // out, so Log out shows only for accounts Firebase can restore.
      if (kShowLogout && !_anon) ...[
        _ActionButton(
          label: 'Log out',
          icon: LucideIcons.logOut300,
          busy: _accountBusy,
          onTap: _logOut,
        ),
        const SizedBox(height: 12),
      ],
      _ActionButton(
        label: 'Delete account',
        icon: LucideIcons.trash2300,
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
          fontWeight: FontWeight.w600,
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
            // A long email shrinks to one line; it is never cut in half.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                text,
                maxLines: 1,
                style: PbText.input.copyWith(color: PbColors.muted),
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (onEdit == null)
            Icon(LucideIcons.lock300, size: 18, color: PbColors.muted)
          else
            PbPressable(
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
          ? Icon(LucideIcons.user300, size: 38, color: PbColors.indigo)
          : Text(
              t.characters.first.toUpperCase(),
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 38,
                fontWeight: FontWeight.w600,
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
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            style: PbText.button.copyWith(color: c),
                          ),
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
            Icon(LucideIcons.check300, size: 16, color: PbColors.blue),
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

/// "I'm using Powerbunk as a Driver / Host": shows the side the app is on
/// now. Tapping the other one switches to it.
class SideSwitch extends StatelessWidget {
  const SideSwitch({super.key, required this.onChanged});

  final ValueChanged<HomeTab> onChanged;

  @override
  Widget build(BuildContext context) {
    final HomeTab now = context.select<OnboardingState, HomeTab>((s) => s.tab);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(PbRadii.row),
        boxShadow: PbColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("I'm using Powerbunk as a", style: PbText.cardTitle),
          const SizedBox(height: 14),
          PbSlideTabs(
            index: now == HomeTab.charge ? 0 : 1,
            onChanged: (i) =>
                onChanged(i == 0 ? HomeTab.charge : HomeTab.host),
            tabs: const [
              PbSlideTab('Driver', icon: LucideIcons.car300),
              PbSlideTab('Host', icon: LucideIcons.plugZap300),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Tap to switch. That side opens straight away, and the app '
            'starts there next time.',
            style: PbText.bodySmall,
          ),
        ],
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
          fontWeight: FontWeight.w600,
          letterSpacing: 0.8,
          color: PbColors.muted,
        ),
      ),
    );
  }
}
