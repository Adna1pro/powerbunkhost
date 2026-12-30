import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/core/theme.dart';
import 'package:powerbunkhost/core/theme_controller.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/auth_gate.dart';
import 'package:powerbunkhost/widgets/pb_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// First open (nothing saved): the app looks the way the phone does.
void main() {
  Future<void> open(WidgetTester t, Brightness phone, Widget home) async {
    SharedPreferences.setMockInitialValues({});
    t.platformDispatcher.platformBrightnessTestValue = phone;
    final ThemeController theme = await ThemeController.load();
    addTearDown(() {
      theme.dispose();
      t.platformDispatcher.clearPlatformBrightnessTestValue();
      PbPalette.isDark = false;
    });
    await t.pumpWidget(
      ListenableBuilder(
        listenable: theme,
        builder: (_, __) => MaterialApp(
          theme: buildPbTheme(),
          builder: (_, child) =>
              PbThemeScope(controller: theme, child: child!),
          home: home,
        ),
      ),
    );
  }

  for (final Brightness phone in Brightness.values) {
    testWidgets('opens ${phone.name} on a ${phone.name} phone', (t) async {
      await open(t, phone, const PbLoadingScreen());
      final bool dark = phone == Brightness.dark;
      final ColoredBox page = t.widget(
        find
            .descendant(
              of: find.byType(PbLoadingScreen),
              matching: find.byType(ColoredBox),
            )
            .first,
      );
      // The same colours as the splash in android/.../res/values*.
      expect(
        page.color,
        dark ? const Color(0xFF0A0A0B) : const Color(0xFFF7F7F7),
      );
      expect(
        pbSystemUi.statusBarIconBrightness,
        dark ? Brightness.light : Brightness.dark,
      );
      expect(SystemChrome.latestStyle, pbSystemUi);
    });
  }

  testWidgets('an open sheet follows when the phone switches', (t) async {
    await open(
      t,
      Brightness.light,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showPbSheet<void>(
            context,
            builder: (_) => const SizedBox(height: 200, child: Text('sheet')),
          ),
          child: const Text('open'),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    Color? sheet() => t
        .widget<Material>(
          find
              .descendant(
                of: find.byType(BottomSheet),
                matching: find.byType(Material),
              )
              .first,
        )
        .color;
    expect(sheet(), const Color(0xFFF7F7F7));
    t.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await t.pumpAndSettle();
    expect(sheet(), const Color(0xFF0A0A0B));
  });
}
