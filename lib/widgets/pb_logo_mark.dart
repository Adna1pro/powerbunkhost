import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';
import 'package:powerbunkhost/widgets/pb_wordmark.dart';

/// The Powerbunk logo as a button (opens Support), at the size it has at
/// the top left of every screen. The tap area is 44 high.
class PbLogoMark extends StatelessWidget {
  const PbLogoMark({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: 'Support',
    excludeSemantics: true,
    child: PbPressable(
      onTap: onTap,
      child: SizedBox(
        height: 44,
        child: Center(
          widthFactor: 1,
          child: PbWordmark(height: PbWordmark.barHeight, color: PbColors.ink),
        ),
      ),
    ),
  );
}
