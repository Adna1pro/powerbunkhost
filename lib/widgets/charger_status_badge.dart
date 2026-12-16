import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/charger.dart';

/// Small pill showing a charger's status (Draft, In review, Live…):
/// a check when it is Live, a clock otherwise. (H3)
class ChargerStatusBadge extends StatelessWidget {
  const ChargerStatusBadge({super.key, required this.charger});

  final Charger charger;

  @override
  Widget build(BuildContext context) {
    final bool ok = charger.stage == ChargerStage.live;
    final Color tint = ok ? PbColors.purpleTint : PbColors.orangeTint;
    final Color fg = ok ? PbColors.blue : PbColors.burntOrange;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(PbRadii.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ok ? LucideIcons.check : LucideIcons.clock, size: 13, color: fg),
          const SizedBox(width: 5),
          Text(
            charger.statusLabel,
            style: PbText.chip.copyWith(fontSize: 12, color: fg),
          ),
        ],
      ),
    );
  }
}
