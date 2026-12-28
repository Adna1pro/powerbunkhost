// lib/widgets/charger_card.dart
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/widgets/charger_status_badge.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// One charger: name, address, the status it has now with what that
/// means, and the host's next step if there is one.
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

  /// The next step, when it is the host's turn.
  String? get _nextStep => switch (charger.stage) {
    ChargerStage.addDetails ||
    ChargerStage.detailsInProgress => 'Finish adding it',
    ChargerStage.changesNeeded => 'Fix it',
    _ => charger.pendingChange != null && charger.canChange
        ? 'Finish your changes'
        : null,
  };

  @override
  Widget build(BuildContext context) {
    final String? nextStep = _nextStep;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(PbRadii.row),
        boxShadow: PbColors.cardShadow,
      ),
      child: Material(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(PbRadii.row),
        child: InkWell(
          borderRadius: BorderRadius.circular(PbRadii.row),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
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
                            style: PbText.input.copyWith(
                              height: 1.25,
                              letterSpacing: -0.3,
                            ),
                          ),
                          if (address.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              address,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PbText.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    _RoundAction(
                      icon: LucideIcons.mapPin300,
                      label: 'Show on map',
                      onTap: onMap,
                    ),
                    const SizedBox(width: 8),
                    _RoundAction(
                      icon: LucideIcons.pencil300,
                      label: 'Edit charger',
                      onTap: onTap,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ChargerStatusBadge(charger: charger),
                const SizedBox(height: 8),
                Text(charger.statusHint, style: PbText.bodySmall),
                if (nextStep != null) ...[
                  const SizedBox(height: 12),
                  PbPressable(
                    onTap: onDetails,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: PbColors.brand,
                        borderRadius: BorderRadius.circular(PbRadii.chip),
                      ),
                      child: Text(
                        nextStep,
                        style: PbText.button.copyWith(fontSize: 15),
                      ),
                    ),
                  ),
                ],
              ],
            ),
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
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: PbPressable(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: PbColors.backdrop,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: 18,
            color: PbColors.ink,
          ),
        ),
      ),
    );
  }
}