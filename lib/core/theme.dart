import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'tokens.dart';

/// Status and navigation bar for the current theme: dark icons on the light
/// page, light icons on the dark one.
SystemUiOverlayStyle get pbSystemUi {
  final Brightness icons = PbPalette.isDark
      ? Brightness.light
      : Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: icons,
    // iOS names the bar's background, not its icons.
    statusBarBrightness: PbPalette.isDark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: PbColors.cream,
    systemNavigationBarIconBrightness: icons,
  );
}

/// Material 3 theme built from tokens. Screens inherit this automatically.
/// Reads [PbPalette.isDark], so call it again after the theme changes.
ThemeData buildPbTheme() {
  final bool dark = PbPalette.isDark;
  final scheme = ColorScheme(
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: PbColors.brand,
    onPrimary: PbColors.onBrand,
    secondary: PbColors.brand,
    onSecondary: PbColors.onBrand,
    tertiary: PbColors.brand,
    onTertiary: PbColors.onBrand,
    error: PbColors.error,
    onError: PbColors.white,
    surface: PbColors.cream,
    onSurface: PbColors.ink,
    outline: PbColors.line,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    fontFamily: PbText.family,
    scaffoldBackgroundColor: PbColors.cream,
    canvasColor: PbColors.cream,

    // No ripple, but a soft tint while a row or tile is held down, so every
    // tap gets visible feedback (rows used to show nothing at all).
    splashFactory: NoSplash.splashFactory,
    splashColor: Colors.transparent,
    highlightColor: PbColors.ink.withAlpha(dark ? 0x1A : 0x0F),
    hoverColor: Colors.transparent,

    // Screen changes: a short fade-and-slide on Android, the native swipe
    // on iOS.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),

    textTheme: TextTheme(
      headlineMedium: PbText.h1,
      bodyLarge: PbText.body,
      bodyMedium: PbText.bodySmall,
      labelLarge: PbText.button,
    ).apply(bodyColor: PbColors.ink, displayColor: PbColors.ink),

    appBarTheme: AppBarTheme(
      backgroundColor: PbColors.cream,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      systemOverlayStyle: pbSystemUi,
    ),

    // Sheets take their background from here, not from a colour passed to
    // showModalBottomSheet: that one would stay as it was if the phone
    // switched between light and dark while the sheet is open.
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: PbColors.cream,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PbRadii.sheetTop),
        ),
      ),
    ),

    snackBarTheme: SnackBarThemeData(
      backgroundColor: PbColors.brand,
      behavior: SnackBarBehavior.floating,
      contentTextStyle: PbText.button.copyWith(fontSize: 15),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PbRadii.button),
      ),
    ),
  );
}