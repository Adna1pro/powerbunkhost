import 'package:flutter/material.dart';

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

/// Design tokens: espresso brown and mint, with a dark version of each.
/// Never hardcode colours, radii or spacing in screens: use these.
///
/// Three jobs, three kinds of token:
///  - [ink] is for text and icons that sit on the page or a card.
///  - [brand] fills a button, selected chip or badge, and [onBrand] is the
///    text or icon on top of it. Always use the two together.
///  - [white] is a card or box, [cream] is the page and [sheet] a bottom
///    sheet or form behind it.
///
/// Light mode is brown with mint on it. Dark mode is black pages, espresso
/// boxes and mint accents, so buttons are mint with brown on them. Mint text
/// on a white card is too faint to read (1.7:1), so in light mode mint is
/// only a fill or sits on brown.
class PbColors {
  PbColors._();

  /// The two brand colours. They never change with the theme. Use them
  /// directly only for things drawn on the map; screens use [brand].
  static const Color espresso = Color(0xFF382516);
  static const Color mint = Color(0xFFA2D2C2);

  static Color get cream =>
      PbPalette.pick(const Color(0xFFFAFAFA), const Color(0xFF000000)); // page
  static Color get white =>
      PbPalette.pick(const Color(0xFFFFFFFF), espresso); // cards

  /// Bottom sheets and full-screen forms: white, or black in dark mode so
  /// the [white] cards on them stand out.
  static Color get sheet =>
      PbPalette.pick(const Color(0xFFFFFFFF), const Color(0xFF000000));

  static Color get ink => PbPalette.pick(
    const Color(0xFF0A0A0A),
    const Color(0xFFF5F1EC),
  ); // main text

  /// Filled buttons, selected chips, badges, switches that are on.
  static Color get brand => PbPalette.pick(espresso, mint);

  /// Text and icons on top of [brand].
  static Color get onBrand => PbPalette.pick(mint, espresso);

  /// Round map buttons and other soft accent fills. [ink] reads on it.
  static Color get mintFill => PbPalette.pick(mint, espresso);

  /// Pale mint: icon tiles, "free now" badges and the look of a card while
  /// it is touched. [mintInk] is the text or icon on it.
  static Color get mintTint =>
      PbPalette.pick(const Color(0xFFE4F2ED), const Color(0xFF23392F));
  static Color get mintInk => PbPalette.pick(const Color(0xFF1D5A47), mint);

  /// The thick lower edge that makes a card look like a button.
  static Color get cardEdge =>
      PbPalette.pick(const Color(0xFFD3CDC8), const Color(0xFF6A5140));

  /// The groove a [brand] thumb slides in, and the number badge on it.
  static Color get track =>
      PbPalette.pick(const Color(0xFFF1F1F1), espresso);
  static Color get countBadge =>
      PbPalette.pick(const Color(0xFFFFFFFF), const Color(0xFF4A3322));

  // Older names for the accent. Headings use indigo, so it stays ink.
  static Color get yellow => brand;
  static Color get blue => brand;
  static Color get indigo => ink;
  static Color get burntOrange =>
      PbPalette.pick(const Color(0xFF404040), const Color(0xFFC4BBB2));

  static Color get orangeTint =>
      PbPalette.pick(const Color(0xFFF1F1F1), const Color(0xFF4A3322));
  static Color get purpleTint => orangeTint;

  /// Kept so existing code compiles. Both ends are the same: no gradients.
  static LinearGradient get brandGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [brand, brand],
  );

  static Color get backdrop => orangeTint;

  /// Panels that carry the white logo (support footer, About, logo button).
  /// Brown in both themes.
  static Color get brandBlock => espresso;

  /// Light grey for disabled or placeholder bits.
  static Color get faint =>
      PbPalette.pick(const Color(0xFFB0B3BB), const Color(0xFF8C7A6B));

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
      PbPalette.pick(const Color(0x1F0A0A0A), const Color(0x33FFFFFF));
  static Color get muted =>
      PbPalette.pick(const Color(0x990A0A0A), const Color(0xB3FFFFFF));
  static Color get focusRing =>
      PbPalette.pick(const Color(0x140A0A0A), const Color(0x29FFFFFF));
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

  /// Buttons: 17sp w700, mint text on a brown button
  static TextStyle get button => TextStyle(
    fontFamily: family,
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: PbColors.onBrand,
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
