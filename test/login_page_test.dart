// ignore_for_file: depend_on_referenced_packages
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_platform_interface/firebase_auth_platform_interface.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:powerbunkhost/core/theme.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/app_user.dart';
import 'package:powerbunkhost/services/auth_service.dart';
import 'package:powerbunkhost/services/demo_otp_service.dart';
import 'package:powerbunkhost/services/login_store.dart';
import 'package:powerbunkhost/services/otp_service.dart';
import 'package:powerbunkhost/services/team_otp_service.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/state/onboarding_state.dart';
import 'package:powerbunkhost/widgets/auth_gate.dart';
import 'package:powerbunkhost/widgets/otp_field.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_services.dart';

class _User extends Fake
    with MockPlatformInterfaceMixin
    implements UserPlatform {
  _User(this.uid, {this.phoneNumber, this.google = false});
  final bool google;
  @override
  final String uid;
  @override
  final String? phoneNumber;
  @override
  bool get isAnonymous => phoneNumber == null && !google;
  @override
  String? get email => null;
  @override
  String? get displayName => null;
  @override
  Future<String> getIdToken(bool forceRefresh) async => 'login-of-$uid';
}

class _Credential extends Fake
    with MockPlatformInterfaceMixin
    implements UserCredentialPlatform {
  _Credential(this.user);
  @override
  final UserPlatform? user;
  @override
  AdditionalUserInfo? get additionalUserInfo => null;
  @override
  AuthCredential? get credential => null;
}

class _Auth extends Fake
    with MockPlatformInterfaceMixin
    implements FirebaseAuthPlatform {
  UserPlatform? user;
  int guests = 0;
  final List<String> tokens = [];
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
  Stream<UserPlatform?> userChanges() => _news.stream;
  @override
  Future<UserCredentialPlatform> signInAnonymously() async {
    say(_User('guest${++guests}'));
    return _Credential(user);
  }

  /// The test tokens look like "uid/phone".
  @override
  Future<UserCredentialPlatform> signInWithCustomToken(String token) async {
    tokens.add(token);
    final List<String> p = token.split('/');
    say(_User(p[0], phoneNumber: p[1]));
    return _Credential(user);
  }

  @override
  Future<void> signOut() async => say(null);
}

class _AuthService extends FakeNothing implements AuthService {
  @override
  Future<void> signOut() => _auth.signOut();
}

class _Users extends FakeNothing implements UserRepository {
  final Map<String, String> phones = {};
  int fails = 0;
  @override
  Future<AppUser?> getUser(String uid) async =>
      AppUser(uid: uid, phone: phones[uid] ?? '');
  @override
  Future<AppUser> syncFromAuth(User u) async => AppUser(uid: u.uid, phone: '');
  @override
  Future<AppUser> ensureUser(User u, {String? phone}) async =>
      AppUser(uid: u.uid, phone: '');
  @override
  Future<void> setPhone(
    String uid,
    String phoneE164, {
    bool verified = false,
    bool acceptedTerms = false,
  }) async {
    if (fails-- > 0) throw Exception('offline');
    phones[uid] = phoneE164;
  }
}

/// The team's server, as agreed: /auth/phone/start and /auth/phone/verify.
class _Server {
  bool? dummy = true;
  String account = 'guest1'; // whose login the token is for
  (int, String)? startError;
  (int, String)? verifyError;
  final List<http.Request> calls = [];

  http.Client get client => MockClient((r) async {
    calls.add(r);
    final Map<String, dynamic> body =
        jsonDecode(r.body) as Map<String, dynamic>;
    http.Response answer(int status, Map<String, Object?> m) =>
        http.Response(jsonEncode(m), status);
    http.Response no((int, String) e) =>
        answer(e.$1, {'success': false, 'code': e.$2, 'message': 'x'});
    if (r.url.path.endsWith('/start')) {
      if (startError != null) return no(startError!);
      return answer(200, {
        'success': true,
        'record': {'expiresInSeconds': 300, 'dummy': ?dummy},
      });
    }
    if (verifyError != null) return no(verifyError!);
    if (body['code'] != '246810') return no((401, 'WRONG_CODE'));
    return answer(200, {
      'success': true,
      'record': {'customToken': '$account/${body['phone']}'},
    });
  });

  TeamOtpService service({bool realOnly = false}) => TeamOtpService(
    baseUrl: 'https://server.test/api/v1/',
    realOnly: realOnly,
    client: client,
  );
}

final _Auth _auth = _Auth();
const Key _screen = ValueKey('screen');
const String _phone = '+919876543210';

void main() {
  late _Users users;
  late OnboardingState nav;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    FirebaseAuthPlatform.instance = _auth;
    final FontLoader font = FontLoader('PlusJakartaSans');
    for (final String w in ['Regular', 'Medium', 'SemiBold']) {
      final File f = File('assets/fonts/PlusJakartaSans-$w.ttf');
      font.addFont(f.readAsBytes().then((b) => ByteData.sublistView(b)));
    }
    await font.load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _auth
      ..user = null
      ..guests = 0
      ..tokens.clear();
    users = _Users();
  });

  /// A start of the app. What it saved on the phone stays between starts.
  Future<void> start(WidgetTester t, OtpService otp) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    await t.pumpWidget(const SizedBox());
    nav = OnboardingState(otp, initialStep: OnboardingStep.phone);
    addTearDown(nav.dispose);
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<OnboardingState>.value(value: nav),
          Provider<UserRepository>.value(value: users),
          Provider<OtpService>.value(value: otp),
          Provider<AuthService>.value(value: _AuthService()),
        ],
        child: RepaintBoundary(
          key: _screen,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildPbTheme(),
            home: const AuthGate(child: Scaffold(body: Text('the map'))),
          ),
        ),
      ),
    );
    for (int i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> settle(WidgetTester t) async {
    for (int i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> send(WidgetTester t, [String n = '9876543210']) async {
    await t.enterText(find.byType(TextField), n);
    await t.pump();
    await t.tap(find.text('Send code'));
    await settle(t);
  }

  Future<void> type(WidgetTester t, String code) async {
    t.state<OtpFieldState>(find.byType(OtpField)).setCode(code);
    await settle(t);
  }

  Future<void> shot(WidgetTester t, String name) async {
    final String? dir = Platform.environment['SHOTS'];
    if (dir == null) return;
    await t.runAsync(() async {
      final ui.Image img = await t
          .renderObject<RenderRepaintBoundary>(find.byKey(_screen))
          .toImage(pixelRatio: 2);
      final ByteData? b = await img.toByteData(format: ui.ImageByteFormat.png);
      File('$dir/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(b!.buffer.asUint8List());
    });
  }

  final Finder loginPage = find.text('Sign in with your phone');
  final Finder map = find.text('the map');

  testWidgets('demo: number, code by itself, then the map', (t) async {
    await start(t, DemoOtpService());
    expect(loginPage, findsOneWidget);
    expect(map, findsNothing);
    await send(t);
    expect(map, findsOneWidget);
    expect(users.phones, {'guest1': _phone});

    await start(t, DemoOtpService()); // opened again: still signed in
    expect(map, findsOneWidget);
  });

  testWidgets('there is no way around it', (t) async {
    await start(t, DemoOtpService());
    expect(find.textContaining('Skip'), findsNothing);
    expect(find.byTooltip('Close'), findsNothing);
    expect(find.text('Use another account'), findsNothing);
    await start(t, DemoOtpService());
    expect(loginPage, findsOneWidget);
    expect(map, findsNothing);
  });

  testWidgets('host logs out: login page, then the map, not Host', (t) async {
    SharedPreferences.setMockInitialValues({'home_side_asha': 'host'});
    _auth.user = _User('asha', phoneNumber: _phone);
    final _Server server = _Server()..account = 'asha';
    await start(t, server.service());
    expect(map, findsOneWidget);
    expect(nav.tab, HomeTab.host);
    await _auth.signOut();
    await settle(t);
    expect(loginPage, findsOneWidget);
    expect(map, findsNothing);
    await send(t);
    await type(t, '246810'); // the same account again
    expect(_auth.user?.uid, 'asha');
    expect(map, findsOneWidget);
    expect(nav.tab, HomeTab.charge);
  });

  testWidgets('a guest from before keeps the same login', (t) async {
    _auth.user = _User('old-guest');
    final _Server server = _Server()..account = 'old-guest';
    await start(t, server.service());
    expect(loginPage, findsOneWidget);
    await send(t);
    await type(t, '246810');
    expect(
      server.calls.last.headers['authorization'],
      'Bearer login-of-old-guest',
    );
    expect(_auth.user?.uid, 'old-guest');
    expect(users.phones, {'old-guest': _phone});
    expect(map, findsOneWidget);
  });

  testWidgets('demo: a number saved before counts', (t) async {
    _auth.user = _User('old-guest');
    users.phones['old-guest'] = _phone;
    await start(t, DemoOtpService());
    expect(map, findsOneWidget);
  });

  testWidgets('Google without a number: asked, or another account', (t) async {
    _auth.user = _User('g', google: true);
    await start(t, DemoOtpService());
    expect(loginPage, findsOneWidget);
    await t.tap(find.text('Use another account'));
    await settle(t);
    expect(_auth.user?.uid, 'guest1');
    expect(loginPage, findsOneWidget);
    expect(find.text('Use another account'), findsNothing);
  });

  testWidgets('a real login never sees the page', (t) async {
    _auth.user = _User('asha', phoneNumber: _phone);
    await start(t, DemoOtpService());
    expect(map, findsOneWidget);
  });

  testWidgets('server: wrong code, back, right code keeps the guest', (
    t,
  ) async {
    final _Server server = _Server();
    await start(t, server.service());
    await send(t);
    expect(find.textContaining('Use the test code'), findsOneWidget);
    await type(t, '111111');
    expect(find.textContaining("didn't match"), findsOneWidget);
    expect(server.calls.length, 2); // a wrong code is not sent twice

    await t.binding.handlePopRoute(); // Android's back button
    await settle(t);
    expect(loginPage, findsOneWidget);
    await t.tap(find.text('Send code'));
    await settle(t);
    expect(server.calls.length, 2); // the code from a moment ago still counts

    await type(t, '246810');
    expect(map, findsOneWidget);
    expect(
      server.calls.last.headers['authorization'],
      'Bearer login-of-guest1',
    );
    expect(users.phones, {'guest1': _phone});
  });

  testWidgets('server: a number with an account opens that account', (t) async {
    final _Server server = _Server()..account = 'asha';
    await start(t, server.service());
    await send(t);
    await type(t, '246810');
    expect(_auth.user?.uid, 'asha');
    expect(map, findsOneWidget);
    expect(loginPage, findsNothing);
    expect(users.phones, {'asha': _phone});
  });

  testWidgets('saving failed: trying again needs no new code', (t) async {
    final _Server server = _Server();
    users.fails = 1;
    await start(t, server.service());
    await send(t);
    await type(t, '246810');
    expect(find.textContaining("Couldn't sign you in"), findsOneWidget);
    await type(t, '246810');
    expect(map, findsOneWidget);
    expect(_auth.tokens.length, 1);
  });

  testWidgets('a failed resend can be tried again', (t) async {
    final _Server server = _Server();
    await start(t, server.service());
    await send(t);
    await t.pump(const Duration(seconds: 31));
    for (int i = 0; i < 31; i++) {
      await t.pump(const Duration(seconds: 1));
    }
    server.startError = (503, 'OTP_UNAVAILABLE');
    await t.tap(find.text('Resend code'));
    await settle(t);
    expect(find.textContaining("can't send codes right now"), findsOneWidget);
    expect(find.text('Checking code…'), findsNothing);
    server.startError = null;
    await t.tap(find.text('Resend code'));
    await settle(t);
    await type(t, '246810');
    expect(map, findsOneWidget);
  });

  test('a store build refuses a server with a test code', () async {
    for (final (bool? dummy, bool works) in [
      (true, false),
      (null, false),
      (false, true),
    ]) {
      final Future<void> f = (_Server()..dummy = dummy)
          .service(realOnly: true)
          .sendOtp(_phone);
      await expectLater(
        f,
        works ? completes : throwsA(isA<OtpSendException>()),
      );
    }
  });

  test('server errors become words the page can show', () async {
    final _Server server = _Server()..verifyError = (409, 'CODE_EXPIRED');
    final TeamOtpService otp = server.service();
    Future<String> said() => otp
        .verifyOtp(_phone, '246810')
        .then((_) => '', onError: (Object e) => (e as OtpException).message);
    expect(await said(), contains('expired'));
    server.verifyError = (409, 'PHONE_CONFLICT');
    expect(await said(), contains('another account'));
    server.verifyError = (429, 'TOO_MANY_ATTEMPTS');
    expect(await said(), contains('Too many'));
  });

  test('with a server only a number on the login counts', () async {
    users.phones['g'] = _phone; // typed in during testing
    const LoginStore store = LoginStore(phoneOnLogin: true);
    _auth.user = _User('g');
    expect(
      await store.needsNumber(FirebaseAuth.instance.currentUser!, users),
      isTrue,
    );
    _auth.user = _User('g', phoneNumber: _phone);
    expect(
      await store.needsNumber(FirebaseAuth.instance.currentUser!, users),
      isFalse,
    );
  });

  for (final bool dark in [false, true]) {
    testWidgets('fits a small phone with large text, dark $dark', (t) async {
      PbPalette.isDark = dark;
      addTearDown(() => PbPalette.isDark = false);
      final String mode = dark ? 'dark' : 'light';
      await start(t, _Server().service());
      await t.runAsync(
        () => precacheImage(
          const AssetImage('assets/brand/pb_logo_white.png'),
          t.element(loginPage),
        ),
      );
      await t.pump();
      await shot(t, 'login-$mode');
      await send(t);
      await shot(t, 'code-$mode');
      t.view.physicalSize = const Size(320, 568);
      t.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      await t.pump();
      await t.binding.handlePopRoute();
      await settle(t);
      expect(loginPage, findsOneWidget);
    });
  }
}
