// lib/p2/core/theme/tokens.dart
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart' show PbColors, PbPalette;

/// Phase 2 tokens, black and white like PbColors. Old names are kept so existing
/// screens compile; only the values changed.
class Tk {
  static Color get primary => PbColors.brand;
  static Color get secondary => PbColors.burntOrange;
  static Color get purple => PbColors.brand;
  static Color get indigo => PbColors.ink;
  static Color get text => PbColors.ink;
  static Color get text2 => PbPalette.pick(const Color(0xFF6B6B6B), const Color(0xFFA8A8AE));
  static Color get inactive => PbPalette.pick(const Color(0xFF8A8A8A), const Color(0xFF8A8A8E));
  static Color get border => PbPalette.pick(const Color(0xFFE5E5E5), const Color(0xFF34343A));
  static Color get surface => PbColors.white;
  static Color get surface2 => PbColors.backdrop;
  static Color get disabled => PbPalette.pick(const Color(0xFFB5B5B5), const Color(0xFF5A5A5A));

  /// Was a red-to-purple gradient. Now solid brand (both ends the same).
  static LinearGradient get cta => LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [primary, primary],
  );

  static const rCard = 20.0;
  static const rInput = 16.0;
  static const rPill = 99.0;
  static const rSheet = 28.0;
  static const padH = 20.0;
  static const gapSection = 26.0;
  static const gapCard = 12.0;
}

/// Text styles, all in Plus Jakarta Sans.
class Ts {
  static const String _f = 'PlusJakartaSans';

  static TextStyle get h1 => TextStyle(
      fontFamily: _f,
      fontSize: 29,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.6,
      color: Tk.text);
  static TextStyle get section => TextStyle(
      fontFamily: _f,
      fontSize: 18,
      fontWeight: FontWeight.w600,
      color: Tk.text);
  static TextStyle get cardTitle => TextStyle(
      fontFamily: _f,
      fontSize: 16,
      fontWeight: FontWeight.w600,
      color: Tk.text);
  static TextStyle get body => TextStyle(
      fontFamily: _f,
      fontSize: 15,
      fontWeight: FontWeight.w400,
      color: Tk.text);
  static TextStyle get hint => TextStyle(
      fontFamily: _f,
      fontSize: 13,
      fontWeight: FontWeight.w400,
      color: Tk.text2);
  static TextStyle get cta => TextStyle(
      fontFamily: _f,
      fontSize: 17,
      fontWeight: FontWeight.w600,
      color: PbColors.onBrand);
}