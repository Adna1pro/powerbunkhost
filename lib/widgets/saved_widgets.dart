import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/saved_charger.dart';

/// "Nearby | Saved" switch at the top of the Chargers sheet.
class SheetModeChips extends StatelessWidget {
  const SheetModeChips({
    super.key,
    required this.showSaved,
    required this.savedCount,
    required this.onChanged,
  });

  final bool showSaved;
  final int savedCount;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Chip(
          icon: LucideIcons.zap,
          text: 'Nearby',
          selected: !showSaved,
          onTap: () => onChanged(false),
        ),
        const SizedBox(width: 8),
        _Chip(
          icon: LucideIcons.bookmark,
          text: savedCount > 0 ? 'Saved ($savedCount)' : 'Saved',
          selected: showSaved,
          onTap: () => onChanged(true),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.icon,
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: text,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: PbMotion.quick,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? PbColors.blue : PbColors.purpleTint,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: selected ? PbColors.onBrand : PbColors.blue,
              ),
              const SizedBox(width: 6),
              Text(
                text,
                style: TextStyle(
                  fontFamily: PbText.family,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? PbColors.onBrand : PbColors.blue,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One saved charger in the Saved list.
class SavedRow extends StatelessWidget {
  const SavedRow({
    super.key,
    required this.saved,
    required this.distance,
    required this.onTap,
  });

  final SavedCharger saved;

  /// "2.3 km", or null when my location is unknown.
  final String? distance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String line = [
      if (saved.chipText.isNotEmpty) saved.chipText,
      if (distance != null) distance!,
    ].join(' · ');
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
        decoration: BoxDecoration(
          color: PbColors.white,
          borderRadius: BorderRadius.circular(PbRadii.row),
          border: Border.all(color: PbColors.line),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    saved.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 16.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: PbColors.indigo,
                    ),
                  ),
                  if (line.isNotEmpty)
                    Text(
                      line,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PbText.bodySmall,
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Icon(
                LucideIcons.chevronRight,
                size: 20,
                color: PbColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
