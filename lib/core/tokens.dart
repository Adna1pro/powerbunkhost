import 'package:flutter/material.dart';

/// Design tokens: black and white.
/// Never hardcode colours, radii or spacing in screens: use these.
///
/// The old brand names (yellow, blue, indigo...) are kept so existing screens
/// still compile, but they now hold black and grey values.
/// Is the app showing its dark palette right now?
///
/// [ThemeController] sets this before the app rebuilds. Every colour token
/// below is a getter that reads it, so a screen picks the right colour the
/// next time it builds, with no change to the screen's code.
class PbPalette {
  PbPalette._();

  static bool isDark = false;

  /// Picks the light or the dark value of a token.
  static Color pick(Color light, Color dark) => isDark ? dark : light;
}

/// Design tokens: black and white, with a dark version of each.
/// Never hardcode colours, radii or spacing in screens: use these.
///
/// In dark mode the palette flips: "ink" (text, buttons) turns near-white and
/// "white" / "cream" (page, cards) turn near-black. Buttons that were black
/// with white text become white with black text.
///
/// The old brand names (yellow, blue, indigo...) are kept so existing screens
/// still compile, but they now hold black and grey values.
class PbColors {
  PbColors._();

  static const _black = Color(0xFF0A0A0A);
  static const _white = Color(0xFFFFFFFF);
  static const _darkPage = Color(0xFF0B0B0C);
  static const _darkCard = Color(0xFF161618);
  static const _darkInk = Color(0xFFF2F2F2);

  static Color get cream => PbPalette.pick(_white, _darkPage); // page
  static Color get white =>
      PbPalette.pick(_white, _darkCard); // cards, text on ink
  static Color get ink => PbPalette.pick(_black, _darkInk); // main text

  // Former brand colours, now black / grey.
  static Color get yellow => ink;
  static Color get blue => ink;
  static Color get indigo => ink;
  static Color get burntOrange =>
      PbPalette.pick(const Color(0xFF404040), const Color(0xFFBDBDBD));

  static Color get orangeTint =>
      PbPalette.pick(const Color(0xFFF4F4F4), const Color(0xFF222225));
  static Color get purpleTint => orangeTint;

  /// Kept so existing code compiles. Both ends are the same: no gradients.
  static LinearGradient get brandGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [ink, ink],
  );

  static Color get backdrop =>
      PbPalette.pick(const Color(0xFFF4F4F4), const Color(0xFF1E1E21));

  /// Panels that carry the white logo (support footer, About, logo button).
  /// Black in light mode; a raised dark grey in dark mode so they still
  /// stand out from the page.
  static Color get brandBlock =>
      PbPalette.pick(const Color(0xFF0A0A0A), const Color(0xFF232326));

  /// Light grey for disabled or placeholder bits.
  static Color get faint =>
      PbPalette.pick(const Color(0xFFB0B3BB), const Color(0xFF5C5C62));

  /// Soft green panels on the Green impact page.
  static Color get greenTint =>
      PbPalette.pick(const Color(0xFFEEF7F0), const Color(0xFF12241A));
  static Color get greenLine =>
      PbPalette.pick(const Color(0xFFCFE8D6), const Color(0xFF1F3B2A));

  // Red is only for errors.
  static Color get error =>
      PbPalette.pick(const Color(0xFFD92D20), const Color(0xFFFF6B5E));
  static Color get errorTint =>
      PbPalette.pick(const Color(0xFFFFF4F2), const Color(0xFF2A1513));

  static Color get line =>
      PbPalette.pick(const Color(0x1F0A0A0A), const Color(0x29FFFFFF));
  static Color get muted =>
      PbPalette.pick(const Color(0x990A0A0A), const Color(0xA3FFFFFF));
  static Color get focusRing =>
      PbPalette.pick(const Color(0x140A0A0A), const Color(0x1FFFFFFF));
}

class PbRadii {
  PbRadii._();

  static const double button = 99; // pill buttons, as in the new design
  static const double field = 20;
  static const double otpBox = 16;
  static const double thumb = 16;
  static const double row = 22;
  static const double card = 28;
  static const double hero = 30;
  static const double sheetTop = 34;
  static const double chip = 99;

  /// Brand tile radius is 30% of its size.
  static double brandTile(double size) => size * 0.30;
}

class PbSpace {
  PbSpace._();

  static const double screenH = 24;
  static const double buttonHeight = 58;
  static const double inputHeight = 60;
  static const double otpHeight = 62;

  /// Extra lift of the main button on the Phone and Host/User screens, so the
  /// primary button sits higher (easier to reach) and at the same height.
  static const double ctaLift = 40;

  /// Bottom CTA area: top 12, sides 24, bottom 28.
  static const EdgeInsets footer = EdgeInsets.fromLTRB(24, 12, 24, 28);
}

class PbMotion {
  PbMotion._();

  /// cubic-bezier(.2,.8,.2,1) from the HTML
  static const Curve curve = Cubic(0.2, 0.8, 0.2, 1);

  static const Duration screen = Duration(milliseconds: 400);
  static const Duration slide = Duration(milliseconds: 350);
  static const Duration sheet = Duration(milliseconds: 450);
  static const Duration quick = Duration(milliseconds: 200);
  static const Duration card = Duration(milliseconds: 250);

  /// Horizontal travel of the screen transition.
  static const double screenOffset = 44;
}

class PbText {
  PbText._();

  static const String family = 'PlusJakartaSans';

  /// H1: 31sp, w800, height 1.12, letter-spacing -0.035em (= -1.085)
  static TextStyle get h1 => TextStyle(
    fontFamily: family,
    fontSize: 31,
    fontWeight: FontWeight.w800,
    height: 1.12,
    letterSpacing: -1.085,
    color: PbColors.indigo,
  );

  /// Card title, e.g. "Individual"
  static TextStyle get cardTitle => TextStyle(
    fontFamily: family,
    fontSize: 19,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.38,
    color: PbColors.indigo,
  );

  /// Body: 16sp, height 1.5, muted
  static TextStyle get body => TextStyle(
    fontFamily: family,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: PbColors.muted,
  );

  static TextStyle get bodySmall => TextStyle(
    fontFamily: family,
    fontSize: 14.5,
    fontWeight: FontWeight.w400,
    height: 1.4,
    color: PbColors.muted,
  );

  static TextStyle get privacy => TextStyle(
    fontFamily: family,
    fontSize: 13.5,
    fontWeight: FontWeight.w400,
    color: PbColors.muted,
  );

  /// Buttons: 17sp w700, white text on a black button
  static TextStyle get button => TextStyle(
    fontFamily: family,
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: PbColors.cream,
  );

  static TextStyle get input => TextStyle(
    fontFamily: family,
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: PbColors.indigo,
  );

  static TextStyle get otp => TextStyle(
    fontFamily: family,
    fontSize: 25,
    fontWeight: FontWeight.w700,
    color: PbColors.indigo,
  );

  static TextStyle get message => TextStyle(
    fontFamily: family,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: PbColors.error,
  );

  /// Links were purple; with no colour left they are underlined instead.
  static TextStyle get link => TextStyle(
    fontFamily: family,
    fontSize: 14.5,
    fontWeight: FontWeight.w700,
    color: PbColors.ink,
    decoration: TextDecoration.underline,
  );

  static TextStyle get chip => TextStyle(
    fontFamily: family,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: PbColors.indigo,
  );

  static TextStyle get tab =>
      const TextStyle(fontFamily: family, fontSize: 15, fontWeight: FontWeight.w700);
}
