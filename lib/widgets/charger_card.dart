// lib/widgets/charger_card.dart
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/widgets/charger_status_badge.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// One charger: name, address, status, and two round actions.
class ChargerCard extends StatelessWidget {
  const ChargerCard({
    super.key,
    required this.charger,
    required this.name,
    required this.address,
    required this.onTap,
    required this.onMap,
    required this.onDetails,
  });

  final Charger charger;
  final String name;
  final String address;
  final VoidCallback onTap;
  final VoidCallback onMap;
  final VoidCallback onDetails;

  String? get _detailsLabel => switch (charger.stage) {
    ChargerStage.addDetails => 'Add details to go live',
    ChargerStage.detailsInProgress => 'Continue details',
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final String? detailsLabel = _detailsLabel;
    return Material(
      color: PbColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PbRadii.card),
        side: BorderSide(color: PbColors.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(PbRadii.card),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: PbText.family,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                        letterSpacing: -0.3,
                        color: PbColors.ink,
                      ),
                    ),
                    if (address.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(LucideIcons.mapPin300,
                              size: 14, color: PbColors.muted),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              address,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PbText.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 10),
                    if (ChargerStatusTrack.fits(charger))
                      ChargerStatusTrack(charger: charger)
                    else
                      ChargerStatusBadge(charger: charger),
                    if (detailsLabel != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: PbPressable(
                          onTap: onDetails,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                            decoration: BoxDecoration(
                              color: PbColors.brand,
                              borderRadius:
                              BorderRadius.circular(PbRadii.chip),
                            ),
                            child: Text(
                              detailsLabel,
                              style: TextStyle(
                                fontFamily: PbText.family,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: PbColors.onBrand,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                children: [
                  _RoundAction(
                    icon: LucideIcons.mapPin300,
                    label: 'Show on map',
                    onTap: onMap,
                    filled: true,
                  ),
                  const SizedBox(height: 8),
                  _RoundAction(
                    icon: LucideIcons.pencil300,
                    label: 'Edit charger',
                    onTap: onTap,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: PbPressable(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: filled ? PbColors.brand : PbColors.white,
            shape: BoxShape.circle,
            border: filled ? null : Border.all(color: PbColors.line),
          ),
          child: Icon(
            icon,
            size: 16,
            color: filled ? PbColors.onBrand : PbColors.ink,
          ),
        ),
      ),
    );
  }
}