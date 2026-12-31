// ignore_for_file: depend_on_referenced_packages
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:powerbunkhost/core/theme.dart';
import 'package:powerbunkhost/core/theme_controller.dart';
import 'package:powerbunkhost/models/app_user.dart';
import 'package:powerbunkhost/screens/profile_screen.dart';
import 'package:powerbunkhost/services/auth_service.dart';
import 'package:powerbunkhost/services/charger_repository.dart';
import 'package:powerbunkhost/services/demo_otp_service.dart';
import 'package:powerbunkhost/services/side_store.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/state/onboarding_state.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_services.dart';

class _User extends Fake
    with MockPlatformInterfaceMixin
    implements UserPlatform {
  _User(this.uid);
  @override
  final String uid;
  @override
  bool get isAnonymous => false;
  @override
  String? get phoneNumber => '+919876543210';
  @override
  String? get email => null;
  @override
  List<UserInfo> get providerData => const [];
  @override
  Future<void> delete() async {
    if (_auth.keepsLogin) {
      throw FirebaseAuthException(code: 'requires-recent-login');
    }
    await _auth.signOut();
  }
}

/// Firebase login that reports a change a moment after the call returned,
/// like the real one.
class _Auth extends Fake
    with MockPlatformInterfaceMixin
    implements FirebaseAuthPlatform {
  UserPlatform? user;
  bool keepsLogin = false;
  final StreamController<UserPlatform?> _news = StreamController.broadcast();

  void say(UserPlatform? u) => _news.add(user = u);

  @override
  FirebaseAuthPlatform delegateFor({required FirebaseApp app}) => this;
  @override
  FirebaseAuthPlatform setInitialValues({
    InternalUserDetails? currentUser,
    String? languageCode,
  }) => this;
  @override
  UserPlatform? get currentUser => user;
  @override
  Stream<UserPlatform?> authStateChanges() => _news.stream;
  @override
  Future<void> signOut() async {
    user = null;
    Timer(const Duration(milliseconds: 200), () => _news.add(null));
  }
}

class _Users extends FakeNothing implements UserRepository {
  Future<void> Function() onDelete = () async {};
  @override
  Future<AppUser?> getUser(String uid) async => null;
  @override
  Future<void> deleteUserData(String uid) => onDelete();
}

class _Chargers extends FakeNothing implements ChargerRepository {
  int deleted = 0;
  @override
  Future<void> deleteAllChargers(String uid) async => deleted++;
}

final _Auth _auth = _Auth();

void main() {
  late OnboardingState nav;
  late _Users users;
  late _Chargers chargers;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    FirebaseAuthPlatform.instance = _auth;
  });

  /// Asha is a host on the Host side, with Profile open.
  Future<void> profile(WidgetTester t) async {
    SharedPreferences.setMockInitialValues({'home_side_asha': 'host'});
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 2400);
    addTearDown(t.view.reset);
    _auth
      ..user = _User('asha')
      ..keepsLogin = false;
    users = _Users();
    chargers = _Chargers();
    nav = OnboardingState(
      DemoOtpService(),
      initialStep: OnboardingStep.dashboard,
    );
    addTearDown(nav.dispose);
    final ThemeController theme = await ThemeController.load();
    addTearDown(theme.dispose);
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<OnboardingState>.value(value: nav),
          Provider<UserRepository>.value(value: users),
          Provider<ChargerRepository>.value(value: chargers),
          ChangeNotifierProvider<ThemeController>.value(value: theme),
          Provider<AuthService>(create: (_) => AuthService()),
        ],
        child: MaterialApp(
          theme: buildPbTheme(),
          home: Scaffold(
            body: Consumer<OnboardingState>(
              builder: (context, s, _) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProfileScreen(),
                  ),
                ),
                child: Text('side: ${s.tab.name}'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(nav.tab, HomeTab.host);
    await t.tap(find.text('side: host'));
    await t.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester t, String row, String button) async {
    await t.ensureVisible(find.text(row));
    await t.tap(find.text(row));
    await t.pumpAndSettle();
    await t.tap(find.text(button).last);
    await t.pump();
    await t.pump();
  }

  /// The news of the logout, then the new guest that AuthGate starts.
  Future<void> newGuest(WidgetTester t) async {
    await t.pump(const Duration(milliseconds: 250));
    _auth.say(_User('guest'));
    await t.pumpAndSettle();
    nav.goTo(OnboardingStep.dashboard);
    await t.pumpAndSettle();
  }

  testWidgets('log out: the map, before Profile is gone', (t) async {
    await profile(t);
    // Signed in with a number only: Google can still be added.
    expect(find.text('Link Google account'), findsOneWidget);
    await confirm(t, 'Log out', 'Log out');
    expect(nav.tab, HomeTab.charge); // Firebase hasn't reported it yet
    await newGuest(t);
    expect(find.text('side: charge'), findsOneWidget);
    expect(find.byType(ProfileScreen), findsNothing);
    // Asha's own choice waits for Asha.
    expect(await const SideStore().load('asha'), HomeTab.host);
    expect(await const SideStore().load('guest'), HomeTab.charge);
  });

  testWidgets('delete account: the map, and nothing remembered', (t) async {
    await profile(t);
    await confirm(t, 'Delete account', 'Delete');
    expect(chargers.deleted, 1);
    expect(nav.tab, HomeTab.charge);
    await newGuest(t);
    expect(find.text('side: charge'), findsOneWidget);
    expect(await const SideStore().load('asha'), HomeTab.charge);
  });

  testWidgets('the login could not be removed: still the map', (t) async {
    await profile(t);
    _auth.keepsLogin = true;
    await confirm(t, 'Delete account', 'Delete');
    expect(nav.tab, HomeTab.charge);
    expect(find.textContaining('Your data is deleted'), findsOneWidget);
    await newGuest(t);
    expect(find.text('side: charge'), findsOneWidget);
  });

  for (final bool hangs in [false, true]) {
    testWidgets('deleting ${hangs ? 'hangs' : 'fails'} halfway: '
        'the map, and it says so', (t) async {
      await profile(t);
      users.onDelete = () => hangs
          ? Completer<void>().future
          : Future<void>.error(Exception('offline'));
      await confirm(t, 'Delete account', 'Delete');
      if (hangs) await t.pump(const Duration(seconds: 31));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.textContaining("isn't fully deleted yet"), findsOneWidget);
      await t.pumpAndSettle();
      expect(find.text('side: charge'), findsOneWidget);
      expect(find.byType(ProfileScreen), findsNothing);
      expect(_auth.user?.uid, 'asha'); // still signed in, to try again
      expect(await const SideStore().load('asha'), HomeTab.charge);
    });
  }
}
