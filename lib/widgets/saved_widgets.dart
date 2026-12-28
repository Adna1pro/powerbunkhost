import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/features/charge/charge_widgets.dart';
import 'package:powerbunkhost/models/saved_charger.dart';
import 'package:powerbunkhost/widgets/pb_slide_tabs.dart';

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
  Widget build(BuildContext context) => PbSlideTabs(
    index: showSaved ? 1 : 0,
    onChanged: (i) => onChanged(i == 1),
    tabs: [
      const PbSlideTab('Nearby', icon: LucideIcons.zap),
      PbSlideTab('Saved', icon: LucideIcons.bookmark, count: savedCount),
    ],
  );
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
  Widget build(BuildContext context) => ChargeRowCard(
    name: saved.name,
    icon: LucideIcons.bookmark,
    distance: distance ?? '',
    meta: saved.chipText.isNotEmpty
        ? saved.chipText
        : (distance == null ? 'Saved charger' : ''),
    selected: false,
    onTap: onTap,
  );
}
