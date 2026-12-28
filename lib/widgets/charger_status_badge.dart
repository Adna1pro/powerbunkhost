import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/charger.dart';

/// Small pill with the one status a charger has now (In review, Live…).
class ChargerStatusBadge extends StatelessWidget {
  const ChargerStatusBadge({super.key, required this.charger});

  final Charger charger;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color tint, Color fg) = switch (charger.stage) {
      ChargerStage.live => (
        LucideIcons.check300,
        PbColors.mintTint,
        PbColors.mintInk,
      ),
      ChargerStage.changesNeeded || ChargerStage.rejected => (
        LucideIcons.info300,
        PbColors.errorTint,
        PbColors.error,
      ),
      ChargerStage.addDetails || ChargerStage.detailsInProgress => (
        LucideIcons.pencil300,
        PbColors.backdrop,
        PbColors.ink,
      ),
      ChargerStage.verified || ChargerStage.suspended => (
        LucideIcons.pause300,
        PbColors.backdrop,
        PbColors.ink,
      ),
      _ => (LucideIcons.clock300, PbColors.backdrop, PbColors.ink),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(PbRadii.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 6),
          Text(
            charger.statusLabel,
            style: PbText.chip.copyWith(fontSize: 13.5, color: fg),
          ),
        ],
      ),
    );
  }
}
