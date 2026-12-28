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
  );
  OutlineInputBorder b(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(Tk.rInput),
    borderSide: BorderSide(color: c, width: 1.5),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: Tk.text, displayColor: Tk.text),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Tk.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      hintStyle: TextStyle(
          fontFamily: 'PlusJakartaSans', fontSize: 15, color: Tk.disabled),
      enabledBorder: b(Tk.border),
      focusedBorder: b(Tk.primary),
      border: b(Tk.border),
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: Tk.primary),
  );
}