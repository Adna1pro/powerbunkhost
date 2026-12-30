// lib/p2/core/theme/app_theme.dart
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart' show PbColors, PbPalette;
import 'tokens.dart';

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'PlusJakartaSans',
    colorScheme: (PbPalette.isDark ? ColorScheme.dark : ColorScheme.light)(
      primary: Tk.primary,
      onPrimary: PbColors.onBrand,
      secondary: Tk.secondary,
      surface: Tk.surface,
      onSurface: Tk.text,
      surfaceTint: Colors.transparent,
    ),
    scaffoldBackgroundColor: PbColors.sheet,
    // Set here, not per sheet, so an open sheet follows a light/dark switch.
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: PbColors.sheet,
      surfaceTintColor: Colors.transparent,
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: Tk.text, displayColor: Tk.text),
    textSelectionTheme: TextSelectionThemeData(cursorColor: Tk.primary),
  );
}