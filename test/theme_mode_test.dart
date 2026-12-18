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
    // Text on buttons keeps contrast: ink and white swap places.
    expect(PbColors.white.computeLuminance(), lessThan(0.1));
    expect(PbColors.ink.computeLuminance(), greaterThan(0.8));

    final ThemeController again = await ThemeController.load();
    expect(again.mode, ThemeMode.dark);
    await again.setMode(ThemeMode.light);
    expect(PbPalette.isDark, isFalse);
  });
}
