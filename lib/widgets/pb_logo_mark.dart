import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// White PB logo inside a brown circle. Tappable when [onTap] is set.
class PbLogoMark extends StatelessWidget {
  const PbLogoMark({super.key, this.size = 40, this.onTap});

  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: 'Support',
      child: PbPressable(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          padding: EdgeInsets.all(size * 0.2),
          decoration: BoxDecoration(
            color: PbColors.brandBlock,
            shape: BoxShape.circle,
          ),
          child: Image.asset('assets/brand/pb_logo_white.png',
              fit: BoxFit.contain),
        ),
      ),
    );
  }
}