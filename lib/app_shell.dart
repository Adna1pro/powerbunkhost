import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/screens/dashboard_screen.dart';
import 'package:powerbunkhost/state/onboarding_state.dart';
import 'package:provider/provider.dart';
import 'package:powerbunkhost/screens/phone_screen.dart';
import 'package:powerbunkhost/screens/otp_screen.dart';
import 'package:powerbunkhost/screens/property_screen.dart';
import 'package:powerbunkhost/screens/facility_screen.dart';
import 'package:powerbunkhost/screens/location_screen.dart';
import 'package:powerbunkhost/screens/success_screen.dart';
/// Hosts the 7 screens. Animates between them (slide 44px + fade, 400ms)
/// and maps Android's back button to the onboarding back step.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool _precached = false;

  static const List<String> _images = [
    'assets/brand/pb_logo_white.png',
    'assets/welcome_illustration.png',
    'assets/house.jpg',
    'assets/restaurant.jpg',
    'assets/socket.jpg',
    'assets/wallbox.jpg',
    'assets/portable.jpg',
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;
    for (final path in _images) {
      precacheImage(AssetImage(path), context);
    }
  }

  /// Each later task replaces one placeholder below with the real screen.
  Widget _buildStep(OnboardingStep step) {
    switch (step) {
      case OnboardingStep.phone:
        return const PhoneScreen();
      case OnboardingStep.otp:
        return const OtpScreen();
      case OnboardingStep.property:
        return const PropertyScreen();
      case OnboardingStep.facility:
        return const FacilityScreen();
      case OnboardingStep.location:
        return const LocationScreen();
      case OnboardingStep.success:
        return const SuccessScreen();
      case OnboardingStep.dashboard:
        return const DashboardScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild only when the step or direction changes.
    final (OnboardingStep step, bool forward, bool canGoBack) =
    context.select<OnboardingState, (OnboardingStep, bool, bool)>(
          (s) => (s.step, s.isForward, s.canGoBack),
    );

    final bool reduceMotion = MediaQuery.of(context).disableAnimations;
    final double width = MediaQuery.of(context).size.width;
    final Duration duration = reduceMotion ? Duration.zero : PbMotion.screen;
    final double dir = forward ? 1 : -1;
    final Key currentKey = ValueKey(step);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness:
            PbPalette.isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness:
            PbPalette.isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: PbColors.cream,
        systemNavigationBarIconBrightness:
            PbPalette.isDark ? Brightness.light : Brightness.dark,
      ),
      child: PopScope(
        canPop: !canGoBack,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) context.read<OnboardingState>().back();
        },
        child: ColoredBox(
          color: PbColors.cream,
          child: AnimatedSwitcher(
            duration: duration,
            reverseDuration: duration,
            switchInCurve: PbMotion.curve,
            switchOutCurve: PbMotion.curve.flipped,
            layoutBuilder: (current, previous) => Stack(
              fit: StackFit.expand,
              children: [...previous, if (current != null) current],
            ),
            transitionBuilder: (child, animation) {
              final bool incoming = child.key == currentKey;
              return AnimatedBuilder(
                animation: animation,
                builder: (context, c) {
                  final double t = 1 - animation.value;
                  final double dx = incoming
                      ? PbMotion.screenOffset * dir * t // slide in 44px
                      : -0.28 * width * dir * t; // old screen drifts away
                  return Opacity(
                    opacity: animation.value.clamp(0.0, 1.0),
                    child: Transform.translate(offset: Offset(dx, 0), child: c),
                  );
                },
                child: child,
              );
            },
            child: KeyedSubtree(key: currentKey, child: _buildStep(step)),
          ),
        ),
      ),
    );
  }
}

