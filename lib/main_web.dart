import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:powerbunkhost/app_shell.dart';
import 'package:powerbunkhost/services/auth_service.dart';
import 'package:powerbunkhost/widgets/auth_gate.dart';
import 'package:powerbunkhost/core/theme.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/firebase_options.dart';
import 'package:powerbunkhost/services/charger_repository.dart';
import 'package:powerbunkhost/services/demo_otp_service.dart';
import 'package:powerbunkhost/services/host_registration_service.dart';
import 'package:powerbunkhost/services/otp_service.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/state/onboarding_state.dart';
import 'package:provider/provider.dart';

/// WEB entry point. The phone app does not use this file (it starts from
/// lib/main.dart). Build the website with:
///   flutter build web -t lib/main_web.dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  final User? savedUser = await FirebaseAuth.instance.authStateChanges().first;

  if (savedUser != null) {
    UserRepository().ensureUser(savedUser).then((_) {}).catchError((Object e) {
      debugPrint('ensureUser at startup failed: $e');
    });
  }

  runApp(PowerbunkHostWebApp(startLoggedIn: savedUser != null));
}

class PowerbunkHostWebApp extends StatelessWidget {
  const PowerbunkHostWebApp({super.key, this.startLoggedIn = false});

  final bool startLoggedIn;

  /// Widest the onboarding gets on a big screen (a comfortable phone-like column).
  static const double _maxWidth = 480;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<OtpService>(create: (_) => DemoOtpService()),
        Provider<UserRepository>(create: (_) => UserRepository()),
        Provider<ChargerRepository>(create: (_) => ChargerRepository()),
        Provider<AuthService>(create: (_) => AuthService()),
        Provider<HostRegistrationService>(
          create: (_) => MockHostRegistrationService(),
        ),
        ChangeNotifierProvider<OnboardingState>(
          create: (ctx) => OnboardingState(
            ctx.read<OtpService>(),
            registration: ctx.read<HostRegistrationService>(),
            users: ctx.read<UserRepository>(),
            chargers: ctx.read<ChargerRepository>(),
            initialStep:
            startLoggedIn ? OnboardingStep.dashboard : OnboardingStep.phone,
          ),
        ),
      ],
      child: MaterialApp(
        title: 'Powerbunk',
        debugShowCheckedModeBanner: false,
        theme: buildPbTheme(),
        // Centre the app in a column on wide screens. On a phone browser
        // the screen is narrower than 480, so nothing changes there.
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          final double w = math.min(mq.size.width, _maxWidth);
          return ColoredBox(
            color: PbColors.backdrop,
            child: Center(
              child: SizedBox(
                width: w,
                child: MediaQuery(
                  data: mq.copyWith(size: Size(w, mq.size.height)),
                  child: ClipRect(child: child ?? const SizedBox.shrink()),
                ),
              ),
            ),
          );
        },
        home: const AuthGate(child: AppShell()),
      ),
    );
  }
}