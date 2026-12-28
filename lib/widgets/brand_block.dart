import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_wordmark.dart';

/// The Powerbunk logo at the top left of the sign-in screens, at the same
/// size as on every other screen.
class BrandBlock extends StatelessWidget {
  const BrandBlock({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(0, 6, 0, 10),
    child: Align(
      alignment: Alignment.centerLeft,
      child: PbWordmark(height: PbWordmark.barHeight, color: PbColors.ink),
    ),
  );
}
