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

/// Design tokens: black and white, with a dark version of each. Never
/// hardcode colours, radii or spacing in screens.
///
/// The rules behind them:
///  - One filled button per screen: [brand] with [onBrand] on it (black in
///    light mode, near-white in dark mode).
///  - Picked or touched things turn grey: [mintTint] with [mintInk] on it.
///  - The only colours are green for "free" ([freeDot]) and red for errors.
///  - Everything else is neutral and has no outline: [cream] is the page,
///    [sheet] a bottom sheet or form, [white] a card on it, [ink] the text.
///
/// Some tokens still carry the name of an older colour (yellow, blue,
/// mint...) so the screens keep compiling. They hold black and grey values.
class PbColors {
  PbColors._();

  static const Color _black = Color(0xFF0A0A0A);
  static const Color _white = Color(0xFFFFFFFF);
  static const Color _darkPage = Color(0xFF0A0A0B);
  static const Color _darkCard = Color(0xFF1A1A1D);
  static const Color _darkInk = Color(0xFFF2F2F2);

  /// Page. A hair off white in light mode, so the white cards show without
  /// an outline.
  static Color get cream =>
      PbPalette.pick(const Color(0xFFF7F7F7), _darkPage);
  static Color get white => PbPalette.pick(_white, _darkCard); // cards

  /// Bottom sheets and full-screen forms, so the [white] cards stand out
  /// without needing an outline.
  static Color get sheet => cream;

  static Color get ink => PbPalette.pick(_black, _darkInk); // main text

  /// Filled buttons, selected chips, badges, switches that are on.
  static Color get brand => ink;

  /// Text and icons on top of [brand].
  static Color get onBrand => PbPalette.pick(_white, _darkPage);

  /// Charger pins: black in both themes, with a white ring, so they read on
  /// light, dark and satellite maps alike.
  static const Color pin = _black;

  /// Round map buttons. [ink] reads on it.
  static Color get mintFill => white;

  /// A picked or touched card. [mintInk] is the text or icon on it.
  static Color get mintTint =>
      PbPalette.pick(const Color(0xFFE9E9E9), const Color(0xFF34343A));
  static Color get mintInk => ink;

  /// The small green dot beside "1 of 2 free" and on the map pins.
  static const Color freeDot = Color(0xFF16A34A);

  /// The outline of quiet buttons.
  static Color get cardEdge =>
      PbPalette.pick(const Color(0xFFDEDEDE), const Color(0xFF34343A));

  /// The groove a [thumb] slides in (Nearby / Saved).
  static Color get track =>
      PbPalette.pick(const Color(0xFFECECEC), const Color(0xFF151517));
  static Color get thumb => PbPalette.pick(_white, const Color(0xFF2A2A2F));

  // Older names for the accent, now all black or grey.
  static Color get yellow => brand;
  static Color get blue => brand;
  static Color get indigo => ink;
  static Color get burntOrange =>
      PbPalette.pick(const Color(0xFF404040), const Color(0xFFBDBDBD));

  /// Quiet fills: chips, icon tiles, secondary buttons.
  static Color get orangeTint =>
      PbPalette.pick(const Color(0xFFF0F0F0), const Color(0xFF2A2A2F));
  static Color get purpleTint => orangeTint;

  /// Kept so existing code compiles. Both ends are the same: no gradients.
  static LinearGradient get brandGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [brand, brand],
  );

  static Color get backdrop => orangeTint;

  /// Panels that carry the white logo (support footer, About, Green impact).
  /// Black, or a raised dark grey in dark mode so they still stand out.
  static Color get brandBlock =>
      PbPalette.pick(_black, const Color(0xFF26262B));

  /// First-time tips: the card, its second button, the dark layer over the
  /// page and the ring around the button a tip is about.
  static Color get tip => PbPalette.pick(_white, const Color(0xFF26262B));
  static Color get tipSoft =>
      PbPalette.pick(const Color(0xFFF0F0F0), const Color(0xFF3A3A40));
  static const Color scrim = Color(0xFF000000);
  static const Color ring = _white;

  /// Light grey for disabled or placeholder bits.
  static Color get faint =>
      PbPalette.pick(const Color(0xFFB0B3BB), const Color(0xFF6A6A70));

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
      PbPalette.pick(const Color(0x140A0A0A), const Color(0x1AFFFFFF));
  static Color get muted =>
      PbPalette.pick(const Color(0xFF666666), const Color(0xFFB3B3B6));
  static Color get focusRing =>
      PbPalette.pick(const Color(0x140A0A0A), const Color(0x29FFFFFF));

  /// The one soft shadow under cards. Nothing in dark mode.
  static List<BoxShadow> get cardShadow => PbPalette.isDark
      ? const []
      : const [
          BoxShadow(
            color: Color(0x0D0A0A0A),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ];

  /// Under things that float on the map (search bar, buttons, cards).
  static List<BoxShadow> get floatShadow => [
    BoxShadow(
      color: PbPalette.pick(const Color(0x1A0A0A0A), const Color(0x73000000)),
      blurRadius: 18,
      offset: const Offset(0, 4),
    ),
  ];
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

  /// H1: 31sp, w600, height 1.12, letter-spacing -0.035em (= -1.085)
  static TextStyle get h1 => TextStyle(
    fontFamily: family,
    fontSize: 31,
    fontWeight: FontWeight.w600,
    height: 1.12,
    letterSpacing: -1.085,
    color: PbColors.indigo,
  );

  /// Card title, e.g. "Individual"
  static TextStyle get cardTitle => TextStyle(
    fontFamily: family,
    fontSize: 19,
    fontWeight: FontWeight.w600,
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

  /// Buttons: 17sp w600
  static TextStyle get button => TextStyle(
    fontFamily: family,
    fontSize: 17,
    fontWeight: FontWeight.w600,
    color: PbColors.onBrand,
  );

  static TextStyle get input => TextStyle(
    fontFamily: family,
    fontSize: 17,
    fontWeight: FontWeight.w600,
    color: PbColors.indigo,
  );

  static TextStyle get otp => TextStyle(
    fontFamily: family,
    fontSize: 25,
    fontWeight: FontWeight.w600,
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
    fontWeight: FontWeight.w600,
    color: PbColors.ink,
    decoration: TextDecoration.underline,
  );

  static TextStyle get chip => TextStyle(
    fontFamily: family,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: PbColors.indigo,
  );

  static TextStyle get tab =>
      const TextStyle(fontFamily: family, fontSize: 15, fontWeight: FontWeight.w600);
}
