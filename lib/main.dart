import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:powerbunkhost/app_shell.dart';
import 'package:powerbunkhost/services/station_index.dart';
import 'package:powerbunkhost/services/station_photo_service.dart';
import 'package:powerbunkhost/core/theme.dart';
import 'package:powerbunkhost/core/theme_controller.dart';
import 'package:powerbunkhost/firebase_options.dart';
import 'package:powerbunkhost/services/report_repository.dart';
import 'package:powerbunkhost/services/saved_repository.dart';
import 'package:powerbunkhost/services/api/api_client.dart';
import 'package:powerbunkhost/services/api/api_repositories.dart';
import 'package:powerbunkhost/services/api/team_api_client.dart';
import 'package:powerbunkhost/services/api/team_api_repositories.dart';
import 'package:powerbunkhost/services/auth_service.dart';
import 'package:powerbunkhost/services/charger_repository.dart';
import 'package:powerbunkhost/services/demo_otp_service.dart';
import 'package:powerbunkhost/services/ev_catalog_sync.dart';
import 'package:powerbunkhost/services/host_registration_service.dart';
import 'package:powerbunkhost/services/otp_service.dart';
import 'package:powerbunkhost/services/station_repository.dart';
import 'package:powerbunkhost/services/team_otp_service.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/services/vehicle_repository.dart';
import 'package:powerbunkhost/services/ocm_service.dart';
import 'package:powerbunkhost/services/firebase_otp_service.dart';
import 'package:powerbunkhost/services/google_ev_service.dart';
import 'package:powerbunkhost/services/engagement_repository.dart';
import 'package:powerbunkhost/services/public_charger_repository.dart';
import 'package:powerbunkhost/services/request_repository.dart';
import 'package:powerbunkhost/services/session_repository.dart';
import 'package:powerbunkhost/state/onboarding_state.dart';
import 'package:powerbunkhost/widgets/auth_gate.dart';
import 'package:powerbunkhost/widgets/update_gate.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  // Release builds print nothing to the phone's log (it can show uids, Google
  // replies and errors to anyone with a USB cable). Debug builds still do.
  if (kReleaseMode) debugPrint = (String? message, {int? wrapWidth}) {};

  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint('Firebase connected to: ${Firebase.app().options.projectId}');
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  // Firebase restores a saved login from the device. The first event of
  // this stream says who is logged in right now (null = nobody).
  // From here on, AuthGate creates / updates the profile and picks the
  // first screen (phone number, or dashboard).
  final User? savedUser = await FirebaseAuth.instance.authStateChanges().first;

  // Saved light / dark choice, read before the first frame (no flash).
  final ThemeController theme = await ThemeController.load();

  runApp(PowerbunkHostApp(startLoggedIn: savedUser != null, theme: theme));
}

class PowerbunkHostApp extends StatelessWidget {
  const PowerbunkHostApp({
    super.key,
    required this.theme,
    this.startLoggedIn = false,
  });

  final bool startLoggedIn;
  final ThemeController theme;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeController>.value(value: theme),
        // Who sends and checks the phone code: the team's server when the
        // build has one, otherwise Firebase SMS (REAL_OTP) or the demo code.
        Provider<OtpService>(
          create: (_) => kOtpApiBase != ''
              ? TeamOtpService()
              : kRealOtp
              ? FirebaseOtpService()
              : DemoOtpService(),
        ),
        Provider<AuthService>(create: (_) => AuthService()),
        Provider<UserRepository>(
          create: (_) => kUseTeamApi
              ? TeamUserRepository()
              : kUseApi
              ? ApiUserRepository()
              : UserRepository(),
        ),
        Provider<ChargerRepository>(
          create: (_) => kUseTeamApi
              ? TeamChargerRepository()
              : kUseApi
              ? ApiChargerRepository()
              : ChargerRepository(),
        ),
        Provider<StationRepository>(create: (_) => StationRepository()),
        Provider<StationIndex>(
          create: (_) => StationIndex()..init(),
          lazy: false,
          dispose: (_, s) => s.dispose(),
        ),
        // EV list for the vehicle pickers: built-in copy first, then the
        // admin-managed list from Firestore.
        Provider<EvCatalogSync>(
          create: (_) =>
              (kUseApi ? ApiEvCatalogSync() : EvCatalogSync())..init(),
          lazy: false,
        ),
        Provider<SavedRepository>(
          create: (_) => kUseTeamApi
              ? TeamSavedRepository()
              : kUseApi
              ? ApiSavedRepository()
              : SavedRepository(),
        ),
        Provider<VehicleRepository>(
          create: (_) => kUseTeamApi
              ? TeamVehicleRepository()
              : kUseApi
              ? ApiVehicleRepository()
              : VehicleRepository(),
        ),
        Provider<SessionRepository>(
          create: (_) => kUseTeamApi
              ? TeamSessionRepository()
              : kUseApi
              ? ApiSessionRepository()
              : SessionRepository(),
        ),
        Provider<RequestRepository>(
          create: (_) => kUseTeamApi
              ? TeamRequestRepository()
              : kUseApi
              ? ApiRequestRepository()
              : RequestRepository(),
        ),
        Provider<PublicChargerRepository>(
          create: (_) => kUseTeamApi
              ? TeamPublicChargerRepository()
              : kUseApi
              ? ApiPublicChargerRepository()
              : PublicChargerRepository(),
        ),
        Provider<OcmService>(create: (_) => OcmService()),
        Provider<GoogleEvService>(create: (_) => GoogleEvService()),
        Provider<StationPhotoService>(create: (_) => StationPhotoService()),
        Provider<EngagementRepository>(
          create: (_) => kUseTeamApi
              ? TeamEngagementRepository()
              : kUseApi
              ? ApiEngagementRepository()
              : EngagementRepository(),
        ),
        Provider<ReportRepository>(
          create: (_) => kUseTeamApi
              ? TeamReportRepository()
              : kUseApi
              ? ApiReportRepository()
              : ReportRepository(),
        ),
        Provider<HostRegistrationService>(
          create: (_) => MockHostRegistrationService(),
        ),
        ChangeNotifierProvider<OnboardingState>(
          create: (ctx) => OnboardingState(
            ctx.read<OtpService>(),
            registration: ctx.read<HostRegistrationService>(),
            users: ctx.read<UserRepository>(),
            chargers: ctx.read<ChargerRepository>(),
            // AuthGate moves this to the phone screen or the dashboard once
            // the account is loaded.
            initialStep: startLoggedIn
                ? OnboardingStep.dashboard
                : OnboardingStep.phone,
          ),
        ),
      ],
      // Rebuilds the app with the new colours when light / dark changes.
      child: ListenableBuilder(
        listenable: theme,
        builder: (context, _) => MaterialApp(
          title: 'Powerbunk',
          debugShowCheckedModeBanner: false,
          theme: buildPbTheme(),
          builder: (context, child) => PbThemeScope(
            controller: theme,
            // Bar icons for pages that don't set their own, so they also
            // follow when the phone switches while such a page is open.
            child: AnnotatedRegion<SystemUiOverlayStyle>(
              value: pbSystemUi,
              child: UpdateGate(child: child!),
            ),
          ),
          home: const AuthGate(child: AppShell()),
        ),
      ),
    );
  }
}
