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
    final Color tint = ok ? PbColors.mintTint : PbColors.backdrop;
    final Color fg = ok ? PbColors.mintInk : PbColors.muted;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(PbRadii.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            ok ? LucideIcons.check300 : LucideIcons.clock300,
            size: 13,
            color: fg,
          ),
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

/// Draft, In review, Live as one joined track, filled up to where the
/// charger is now. Other states (Paused, Needs changes) keep the badge.
class ChargerStatusTrack extends StatelessWidget {
  const ChargerStatusTrack({super.key, required this.charger});

  final Charger charger;

  static const List<String> _steps = ['Draft', 'In review', 'Live'];

  static bool fits(Charger c) => _steps.contains(c.statusLabel);

  @override
  Widget build(BuildContext context) {
    final int now = _steps.indexOf(charger.statusLabel);
    return Semantics(
      label: 'Status: ${charger.statusLabel}',
      excludeSemantics: true,
      child: Row(
        children: [
          for (int i = 0; i < _steps.length; i++) ...[
            if (i > 0) const SizedBox(width: 5),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedContainer(
                    duration: PbMotion.sheet,
                    curve: PbMotion.curve,
                    height: 3,
                    decoration: BoxDecoration(
                      color: i <= now ? PbColors.brand : PbColors.line,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _steps[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PbText.chip.copyWith(
                      fontSize: 12,
                      fontWeight: i == now ? FontWeight.w600 : FontWeight.w500,
                      color: i == now ? PbColors.ink : PbColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
