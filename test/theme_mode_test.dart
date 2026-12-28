import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/core/theme_controller.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('dark mode flips the colour tokens and is saved', () async {
    SharedPreferences.setMockInitialValues({});
    final ThemeController tc = await ThemeController.load();
    expect(tc.mode, ThemeMode.system);

    await tc.setMode(ThemeMode.light);
    final Color lightInk = PbColors.ink;
    await tc.setMode(ThemeMode.dark);
    expect(PbPalette.isDark, isTrue);
    expect(PbColors.ink, isNot(lightInk));
    // Ink (text) and white (cards) swap places.
    expect(PbColors.white.computeLuminance(), lessThan(0.1));
    expect(PbColors.ink.computeLuminance(), greaterThan(0.8));

    final ThemeController again = await ThemeController.load();
    expect(again.mode, ThemeMode.dark);
    await again.setMode(ThemeMode.light);
    expect(PbPalette.isDark, isFalse);
  });

  for (final bool dark in [false, true]) {
    test('colour pairs stay readable (${dark ? 'dark' : 'light'})', () {
      PbPalette.isDark = dark;
      addTearDown(() => PbPalette.isDark = false);

      double contrast(Color a, Color b) {
        final double x = a.computeLuminance() + 0.05;
        final double y = b.computeLuminance() + 0.05;
        return x > y ? x / y : y / x;
      }

      // 4.5 is the WCAG minimum for normal text.
      expect(contrast(PbColors.onBrand, PbColors.brand), greaterThan(4.5));
      expect(contrast(PbColors.brand, PbColors.white), greaterThan(4.5));
      expect(contrast(PbColors.brand, PbColors.backdrop), greaterThan(4.5));
      expect(contrast(PbColors.ink, PbColors.cream), greaterThan(4.5));
      expect(contrast(PbColors.ink, PbColors.white), greaterThan(4.5));
      final Color mutedOnBox = Color.alphaBlend(
        PbColors.muted,
        PbColors.backdrop,
      );
      expect(contrast(mutedOnBox, PbColors.backdrop), greaterThan(4.5));
      expect(contrast(PbColors.error, PbColors.white), greaterThan(4.5));
      expect(contrast(PbColors.ink, PbColors.mintFill), greaterThan(4.5));
      expect(contrast(Colors.white, PbColors.brandBlock), greaterThan(4.5));
      expect(contrast(PbColors.mintInk, PbColors.mintTint), greaterThan(4.5));
      expect(contrast(PbColors.ink, PbColors.mintTint), greaterThan(4.5));
      expect(contrast(PbColors.ink, PbColors.track), greaterThan(4.5));
    });
  }
}
