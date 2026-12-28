import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';

/// The small bar at the top of a bottom sheet.
class PbSheetHandle extends StatelessWidget {
  const PbSheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 44,
      height: 5,
      decoration: BoxDecoration(
        color: PbColors.line,
        borderRadius: BorderRadius.circular(3),
      ),
    ),
  );
}
