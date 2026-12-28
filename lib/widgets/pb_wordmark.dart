import 'package:flutter/material.dart';

/// The Powerbunk wordmark (POWER over BUNK). The file is white, so on a
/// light screen pass a [color] (for example PbColors.indigo): it tints
/// every visible pixel.
class PbWordmark extends StatelessWidget {
  const PbWordmark({super.key, required this.height, this.color});

  final double height;
  final Color? color;

  /// The logo at the top left of a screen: the same size everywhere.
  static const double barHeight = 26;

  static const String asset = 'assets/brand/pb_logo_white.png';

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      asset,
      height: height,
      color: color,
      colorBlendMode: BlendMode.srcIn,
      fit: BoxFit.contain,
      semanticLabel: 'Powerbunk',
      errorBuilder: (_, __, ___) => SizedBox(height: height),
    );
  }
}