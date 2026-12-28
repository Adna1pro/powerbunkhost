// lib/features/phase2/widgets/wordmark.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/tokens.dart';

/// Temporary text wordmark; swap for logo.svg via AssetRegistry later.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key});

  @override
  Widget build(BuildContext context) {
    final s = GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w600);
    return Text.rich(TextSpan(children: [
      TextSpan(text: 'Power', style: s.copyWith(color: Tk.primary)),
      TextSpan(text: 'Bunk', style: s.copyWith(color: Tk.purple)),
    ]));
  }
}
