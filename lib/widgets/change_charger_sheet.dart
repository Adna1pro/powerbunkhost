import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/p2/features/phase2/data/photo_store.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_sheet_handle.dart';

enum ChangeChoice { start, discard }

/// Says what changing a charger involves before it starts: both halves of
/// the questions, then a new check by the team.
Future<ChangeChoice?> showChangeChargerSheet(BuildContext context, Charger c) =>
    showModalBottomSheet<ChangeChoice>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PbRadii.sheetTop),
        ),
      ),
      builder: (_) => ChangeChargerSheet(charger: c),
    );

class ChangeChargerSheet extends StatelessWidget {
  const ChangeChargerSheet({super.key, required this.charger});

  final Charger charger;

  @override
  Widget build(BuildContext context) {
    final bool unsent = charger.pendingChange != null;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PbSheetHandle(),
            const SizedBox(height: 22),
            Text(
              unsent ? 'Finish your changes?' : 'Change this charger?',
              style: PbText.h1.copyWith(fontSize: 27),
            ),
            const SizedBox(height: 8),
            Text(
              unsent
                  ? "You started changing this charger but haven't sent it. "
                        'Your answers are saved.'
                  : "You'll go through the same steps as when you first "
                        'added it.',
              style: PbText.body,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: PbColors.white,
                borderRadius: BorderRadius.circular(PbRadii.row),
                boxShadow: PbColors.cardShadow,
              ),
              child: Column(
                children: [
                  const _Part(
                    LucideIcons.housePlug300,
                    'First, the basics',
                    'Home or business, charger type, location',
                  ),
                  const SizedBox(height: 14),
                  const _Part(
                    LucideIcons.list300,
                    'Then, the details',
                    'Name, ${kHostPhotos ? 'photos, ' : ''}plug, price, hours and extras',
                  ),
                  const SizedBox(height: 14),
                  _Part(
                    LucideIcons.shieldCheck300,
                    charger.isSubmitted
                        ? 'Then we check it again'
                        : 'Then we check it',
                    charger.stage == ChargerStage.live
                        ? 'Drivers keep seeing the old details until you '
                              "send the new ones. Then it's hidden until "
                              "we've checked it."
                        : "Drivers see it once we've checked it.",
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            PbButton(
              label: unsent ? 'Continue' : 'Start',
              onPressed: () => Navigator.of(context).pop(ChangeChoice.start),
            ),
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(
                  context,
                ).pop(unsent ? ChangeChoice.discard : null),
                child: Text(
                  unsent ? 'Throw away my changes' : 'Not now',
                  style: PbText.input.copyWith(
                    fontSize: 16,
                    color: unsent ? PbColors.error : PbColors.ink,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Part extends StatelessWidget {
  const _Part(this.icon, this.title, this.detail);

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 21, color: PbColors.muted),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: PbText.input.copyWith(fontSize: 16)),
            Text(detail, style: PbText.bodySmall),
          ],
        ),
      ),
    ],
  );
}
