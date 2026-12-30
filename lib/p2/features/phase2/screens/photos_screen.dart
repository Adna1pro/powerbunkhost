import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/widgets/pb_tip.dart';
import '../models/models.dart';
import '../router.dart';
import '../state/registration_controller.dart';
import '../widgets/charger_summary_card.dart';
import '../widgets/clean_photo_card.dart';
import '../widgets/clean_photo_sheet.dart';
import '../widgets/step_layout.dart';

/// Step 2: photos of the charger and the parking spot.
class PhotosScreen extends ConsumerWidget {
  const PhotosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reg = ref.watch(regProvider);
    final ctrl = ref.read(regProvider.notifier);
    bool okList(List<Photo> l) =>
        l.isNotEmpty && l.every((p) => p.state == PhotoState.ok);
    final bool adding = [
      reg.parking,
      for (final c in reg.chargers) c.photos,
    ].expand((l) => l).any((p) => p.state == PhotoState.uploading);
    Future<void> tell(Future<String?> upload) async {
      final String? problem = await upload;
      if (problem != null && context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(problem)));
      }
    }

    final bool canContinue =
        okList(reg.parking) && reg.chargers.every((c) => okList(c.photos));

    // Index -1 is the parking spot.
    Widget card(int i, IconData icon, String title, String sub) =>
        CleanPhotoCard(
          icon: icon,
          title: title,
          sub: sub,
          photos: i < 0 ? reg.parking : reg.chargers[i].photos,
          onAdd: () async {
            final path = await pickCleanPhoto(context);
            if (path != null && context.mounted) tell(ctrl.addPhoto(i, path));
          },
          onReplace: (k) async {
            final path = await pickCleanPhoto(context);
            if (path != null && context.mounted) {
              tell(ctrl.addPhoto(i, path, k));
            }
          },
          onRemove: (k) => ctrl.removePhoto(i, k),
          onRetry: (k) => tell(ctrl.retryPhoto(i, k)),
        );

    return StepLayout(
      step: 2,
      title: 'Show drivers your spot',
      description: 'Good photos help drivers find you. Add 1 to 3 of each.',
      missing: adding
          ? 'Adding your photos. This takes a moment.'
          : 'Add at least 1 photo of each.',
      onNext: canContinue ? () => goAfterPhotos(context, ref) : null,
      child: Column(
        children: [
          for (var i = 0; i < reg.chargers.length; i++) ...[
            card(
              i,
              LucideIcons.plug300,
              reg.chargers.length == 1
                  ? 'Your charger'
                  : 'Charger ${i + 1} · ${chargerTypeLabel(reg.chargers[i])}',
              pending(reg.chargers[i]) ||
                      reg.chargers[i].p1 == Phase1Charger.unknown
                  ? 'Show the plug, and the sticker with the model name'
                  : 'Stand close so the plug is clear',
            ),
            const SizedBox(height: 14),
          ],
          card(
            -1,
            LucideIcons.squareParking300,
            'Parking spot',
            'Stand back so the whole space shows',
          ),
          const SizedBox(height: 14),
          const PbTip(
            'Daylight photos work best.',
            icon: LucideIcons.lightbulb300,
          ),
        ],
      ),
    );
  }
}
