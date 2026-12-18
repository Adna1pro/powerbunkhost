// lib/features/phase2/screens/photos_screen.dart
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/p2/core/theme/tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../models/models.dart';
import '../router.dart';
import '../widgets/charger_summary_card.dart';
import '../state/registration_controller.dart';
import '../widgets/clean_photo_card.dart';
import '../widgets/clean_photo_sheet.dart';

Color get _ink => Tk.text;
TextStyle _type(double size, {FontWeight weight = FontWeight.w400, Color? color}) => TextStyle(fontFamily: 'PlusJakartaSans', fontSize: size, fontWeight: weight, color: color ?? _ink);

class PhotosScreen extends ConsumerWidget {
  const PhotosScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reg = ref.watch(regProvider);
    final ctrl = ref.read(regProvider.notifier);
    bool okList(List<Photo> l) => l.isNotEmpty && l.every((p) => p.state != PhotoState.failed);
    final canContinue = okList(reg.parking) && reg.chargers.every((c) => okList(c.photos));
    Future<void> add(int ci, [int? replaceIdx]) async {
      final path = await pickCleanPhoto(context);
      if (path != null && context.mounted) ctrl.addPhoto(ci, path, replaceIdx);
    }
    final single = reg.chargers.length == 1;
    return Scaffold(
      backgroundColor: PbColors.white,
      body: SafeArea(child: Column(children: [
        SizedBox(height: 56, child: Stack(alignment: Alignment.center, children: [
          Text('Powerbunk', style: _type(20, weight: FontWeight.w600)),
          Align(alignment: Alignment.centerLeft, child: IconButton(tooltip: 'Back', icon: Icon(Icons.arrow_back, color: _ink), onPressed: () { if (context.canPop()) context.pop(); })),
        ])),
        Divider(height: 1, color: PbColors.line),
        Expanded(child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Step 2 of 7', style: _type(12, color: PbColors.muted)),
            const SizedBox(height: 7),
            ClipRRect(borderRadius: BorderRadius.circular(5), child: LinearProgressIndicator(value: 2/7, minHeight: 5, backgroundColor: PbColors.line, color: _ink)),
            const SizedBox(height: 20),
            Text('Add photos of your charging space', style: _type(24, weight: FontWeight.w600).copyWith(height: 1.25)),
            const SizedBox(height: 6),
            Text('Help drivers find and recognise your charging space.', style: _type(13, color: PbColors.muted)),
            const SizedBox(height: 20),
            for (var i = 0; i < reg.chargers.length; i++) ...[
              CleanPhotoCard(icon: Icons.power_outlined,
                  title: single ? 'Charger / Socket' : 'Charger ${i + 1} · ${chargerTypeLabel(reg.chargers[i])}',
                  sub: (pending(reg.chargers[i]) || reg.chargers[i].p1 == Phase1Charger.unknown) ? 'Photograph the charger, connector and specification label if available.' : 'Add at least 1 photo (up to 3).',
                  photos: reg.chargers[i].photos, onAdd: () => add(i), onReplace: (k) => add(i, k), onRemove: (k) => ctrl.removePhoto(i, k), onRetry: (k) => ctrl.retryPhoto(i, k)),
              const SizedBox(height: 14),
            ],
            CleanPhotoCard(icon: Icons.directions_car_outlined, title: 'Parking Area', sub: 'Add at least 1 photo (up to 3).', photos: reg.parking, onAdd: () => add(-1), onReplace: (k) => add(-1, k), onRemove: (k) => ctrl.removePhoto(-1, k), onRetry: (k) => ctrl.retryPhoto(-1, k)),
          ]),
        )),
        Padding(padding: const EdgeInsets.fromLTRB(18, 10, 18, 16), child: Semantics(button: true, enabled: canContinue, child: Container(
          height: 52, width: double.infinity,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: canContinue ? null : PbColors.faint, gradient: canContinue ? LinearGradient(colors: [PbColors.ink, PbColors.ink, PbColors.ink]) : null),
          child: Material(color: Colors.transparent, borderRadius: BorderRadius.circular(12), clipBehavior: Clip.antiAlias, child: InkWell(onTap: canContinue ? () => goAfterPhotos(context, ref) : null, child: Center(child: Text('Continue', style: _type(16, weight: FontWeight.w500, color: PbColors.white))))),
        ))),
      ])),
    );
  }
}
