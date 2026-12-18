// lib/p2/core/theme/tokens.dart
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart' show PbPalette;

/// Phase 2 tokens, now black and white. Old names are kept so existing
/// screens compile; only the values changed.
class Tk {
  static Color get primary =>
      PbPalette.pick(const Color(0xFF0A0A0A), const Color(0xFFF2F2F2));
  static Color get secondary =>
      PbPalette.pick(const Color(0xFF404040), const Color(0xFFBDBDBD));
  static Color get purple =>
      PbPalette.pick(const Color(0xFF0A0A0A), const Color(0xFFF2F2F2));
  static Color get indigo =>
      PbPalette.pick(const Color(0xFF0A0A0A), const Color(0xFFF2F2F2));
  static Color get text =>
      PbPalette.pick(const Color(0xFF0A0A0A), const Color(0xFFF2F2F2));
  static Color get text2 =>
      PbPalette.pick(const Color(0xFF6B6B6B), const Color(0xFFA8A8AE));
  static Color get inactive =>
      PbPalette.pick(const Color(0xFF8A8A8A), const Color(0xFF7A7A7A));
  static Color get border =>
      PbPalette.pick(const Color(0xFFE5E5E5), const Color(0xFF34343A));
  static Color get surface =>
      PbPalette.pick(const Color(0xFFFFFFFF), const Color(0xFF0A0A0B));
  static Color get surface2 =>
      PbPalette.pick(const Color(0xFFF4F4F4), const Color(0xFF2A2A2F));
  static Color get disabled =>
      PbPalette.pick(const Color(0xFFB5B5B5), const Color(0xFF5A5A5A));

  /// Was a red-to-purple gradient. Now solid black (both ends the same).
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
      fontWeight: FontWeight.w800,
      letterSpacing: -0.6,
      color: Tk.text);
  static TextStyle get section => TextStyle(
      fontFamily: _f,
      fontSize: 18,
      fontWeight: FontWeight.w700,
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
      color: PbPalette.pick(Colors.white, const Color(0xFF0A0A0B)));
}