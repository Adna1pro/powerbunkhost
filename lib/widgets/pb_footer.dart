import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';

/// Bottom CTA area: white fade behind the button, 12/24/28 padding.
/// Set [visible] to false to slide it down and fade it out (Screens 4 and 5).
class PbFooter extends StatelessWidget {
  const PbFooter({
    super.key,
    required this.child,
    this.visible = true,
    this.extraBottom = 0,
  });

  final Widget child;
  final bool visible;

  /// Lifts the button higher above the bottom edge.
  final double extraBottom;

  @override
  Widget build(BuildContext context) {
    final double inset = MediaQuery.of(context).padding.bottom;
    final double bottom = (inset + 12 > 28 ? inset + 12 : 28) + extraBottom;

    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        duration: PbMotion.sheet,
        curve: PbMotion.curve,
        offset: visible ? Offset.zero : const Offset(0, 1.1),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 300),
          opacity: visible ? 1 : 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(24, 12, 24, bottom),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [PbColors.cream.withAlpha(0), PbColors.cream],
                stops: const [0.0, 0.3],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}