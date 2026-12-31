import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart' show PbColors;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/tokens.dart';
import 'features/phase2/router.dart';
import 'features/phase2/data/photo_store.dart';
import 'features/phase2/data/repositories.dart';
import 'features/phase2/models/models.dart';
import 'features/phase2/state/registration_controller.dart';

/// Phase 2 (full charger details) running inside the Powerbunk app.
/// It has its own state (Riverpod), its own routes (go_router) and its own
/// look. Phase 1 is not touched.
class Phase2Host extends StatelessWidget {
  const Phase2Host({
    super.key,
    this.data,
    this.registration,
    this.photos,
  });

  final Phase1Data? data; // answers from Phase 1
  final RegistrationRepository? registration; // where the answers are saved
  final PhotoStore? photos; // where photos go; null = no photo step

  static Future<void> open(NavigatorState nav,
      {Phase1Data? data,
      RegistrationRepository? registration,
      PhotoStore? photos}) =>
      nav.push(MaterialPageRoute<void>(
          builder: (_) => Phase2Host(
              data: data, registration: registration, photos: photos)));

  @override
  Widget build(BuildContext context) {
    final NavigatorState outer = Navigator.of(context);
    return ProviderScope(
      overrides: [
        exitProvider.overrideWithValue(outer.pop),
        if (data != null)
          phase1RepoProvider.overrideWithValue(_GivenPhase1(data!)),
        if (registration != null)
          registrationRepoProvider.overrideWithValue(registration!),
        photoStoreProvider.overrideWithValue(photos),
      ],
      child: _Phase2App(onExit: outer.pop),
    );
  }
}

class _GivenPhase1 implements Phase1Repository {
  _GivenPhase1(this.data);
  final Phase1Data data;

  @override
  Future<Phase1Data> load() async => data;

  // Phase 2 only opens for chargers the team has approved.
  @override
  Future<bool> isApproved() async => true;
}

class _Phase2App extends ConsumerWidget {
  const _Phase2App({required this.onExit});

  final VoidCallback onExit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(bootProvider);
    final router = ref.watch(routerProvider);

    return PopScope(
      // Back steps through Phase 2's screens; on the first one it leaves.
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (router.canPop()) {
          router.pop();
        } else {
          onExit();
        }
      },
      child: MaterialApp.router(
        title: 'Powerbunk charger details',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        routerConfig: router,
        builder: (context, child) => boot.isLoading
            ? ColoredBox(
          color: PbColors.sheet,
          child: Center(
            child: CircularProgressIndicator(color: Tk.primary),
          ),
        )
            : child!,
      ),
    );
  }
}