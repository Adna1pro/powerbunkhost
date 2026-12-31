import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/theme.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:flutter/services.dart';
import 'package:powerbunkhost/widgets/pb_wordmark.dart';
import 'package:powerbunkhost/screens/phone_login_page.dart';
import 'package:powerbunkhost/services/auth_service.dart';
import 'package:powerbunkhost/services/login_store.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/state/onboarding_state.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:provider/provider.dart';

/// Sits above the whole app. Signing in with a phone number is compulsory:
///   nobody logged in   -> a silent guest (anonymous) login, so the number is
///                         added to it and nothing a guest saved is lost
///   no number yet      -> the login page (phone number and code)
///   a number           -> the map (or Host, if chosen in Profile)
/// Logging out or deleting the account leads to the login page, and from
/// there to the map, never to the Host side.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.child});

  final Widget child;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? _routedKey; // the account the app is already set up for
  String? _routingKey; // the account being set up right now
  String? _error;
  String _syncKey = '';
  bool _guestStarting = false;

  final LoginStore _login = const LoginStore();
  bool _started = false; // somebody was let in or asked before
  bool _askLogin = false; // the login page is showing

  /// Linking Google to a guest keeps the uid, so the app stays where it is.
  /// Signing in to a different, existing account changes the uid: route again.
  static String _routeKeyOf(User u) => u.uid;
  static String _keyOf(User u) => '${u.uid}|${u.email}|${u.displayName}';

  /// Starts a guest session so saved stations and vehicles have an owner.
  Future<void> _startGuest() async {
    if (_guestStarting) return;
    _guestStarting = true;
    try {
      await FirebaseAuth.instance.signInAnonymously();
    } catch (e) {
      debugPrint('Guest sign-in failed: $e');
      if (mounted) {
        setState(
          () => _error =
              "Couldn't start Powerbunk. Check your connection and try again.",
        );
      }
    } finally {
      _guestStarting = false;
    }
  }

  /// Everyone goes straight to the map. Real accounts: also creates /
  /// updates users/{uid} from the login first.
  Future<void> _route(User user) async {
    final UserRepository users = context.read<UserRepository>();
    final OnboardingState nav = context.read<OnboardingState>();
    // A different account: close pages opened on top (e.g. Profile).
    Navigator.of(context).popUntil((r) => r.isFirst);
    try {
      if (!user.isAnonymous) await users.syncFromAuth(user);
      final bool ask = await _login.needsNumber(user, users);
      // Somebody else than at the app's start: on the map, not on Host.
      if (_started) nav.setTab(HomeTab.charge);
      nav.goTo(OnboardingStep.dashboard, forward: true);
      if (!mounted) return;
      setState(() {
        _started = true;
        _askLogin = ask;
        _routedKey = _routeKeyOf(user);
        _syncKey = _keyOf(user);
        _error = null;
      });
    } catch (e) {
      debugPrint('Setting up the account failed: $e');
      if (!mounted) return;
      setState(() {
        _routingKey = null;
        _error =
            "Couldn't load your account. Check your connection and "
            'try again.';
      });
    }
  }

  /// The name / email on the login can arrive a moment after the account
  /// (for example the name typed at sign-up): copy them into the profile.
  void _resync(User user) {
    if (user.isAnonymous) return;
    final String k = _keyOf(user);
    if (k == _syncKey) return;
    _syncKey = k;
    _syncProfile(user);
  }

  Future<void> _syncProfile(User user) async {
    final UserRepository users = context.read<UserRepository>();
    try {
      await users.syncFromAuth(user);
    } catch (e) {
      debugPrint('Profile sync failed: $e');
    }
  }

  /// For a login without a number whose number is on another account.
  Future<void> _useAnother() async {
    try {
      await context.read<AuthService>().signOut();
    } catch (e) {
      debugPrint('Sign-out failed: $e');
    }
  }

  void _retry() => setState(() {
    _error = null;
    _routingKey = null;
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      // userChanges also fires when a guest account gets linked to Google.
      stream: FirebaseAuth.instance.userChanges(),
      initialData: FirebaseAuth.instance.currentUser,
      builder: (context, snap) {
        final User? user = snap.data;
        late final String kind;
        late final Widget body;

        if (user == null) {
          _routedKey = null;
          _routingKey = null;
          if (_error == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _startGuest();
            });
          }
          kind = 'loading';
          body = _error == null
              ? const PbLoadingScreen()
              : _RouteError(message: _error!, onRetry: _retry);
        } else if (_routedKey != _routeKeyOf(user)) {
          final String key = _routeKeyOf(user);
          if (_routingKey != key) {
            _routingKey = key;
            _error = null;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _route(user);
            });
          }
          kind = 'loading';
          body = _error == null
              ? const PbLoadingScreen()
              : _RouteError(message: _error!, onRetry: _retry);
        } else if (_askLogin) {
          _resync(user);
          kind = 'login';
          body = PhoneLoginPage(
            reason: 'Save your vehicles, request a charger or share yours.',
            onDone: () => setState(() => _askLogin = false),
            onUseAnother: user.isAnonymous ? null : _useAnother,
          );
        } else {
          _resync(user);
          kind = 'app';
          body = widget.child;
        }

        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: KeyedSubtree(key: ValueKey(kind), child: body),
        );
      },
    );
  }
}

/// Shown while the login and account load.
@visibleForTesting
class PbLoadingScreen extends StatelessWidget {
  const PbLoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // The same page colour and logo as the system splash before it, so the
    // app opens light or dark in one piece.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: pbSystemUi,
      child: ColoredBox(
        color: PbColors.cream,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PbWordmark(height: 80, color: PbColors.ink),
              const SizedBox(height: 28),
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: PbColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RouteError extends StatelessWidget {
  const _RouteError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PbColors.cream,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Something went wrong', style: PbText.h1),
              const SizedBox(height: 8),
              Text(message, style: PbText.body),
              const SizedBox(height: 24),
              PbButton(label: 'Try again', onPressed: onRetry),
            ],
          ),
        ),
      ),
    );
  }
}
