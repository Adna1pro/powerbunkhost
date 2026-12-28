import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';
import 'package:powerbunkhost/widgets/pb_sheet_handle.dart';
import '../models/models.dart';
import '../router.dart';
import '../state/registration_controller.dart';
import '../widgets/step_layout.dart';

/// On the step itself. The rest of [kAmenityLabels] is in the sheet.
const Map<String, IconData> _main = {
  'washroom': LucideIcons.toilet300,
  'snacks': LucideIcons.coffee300,
  'waiting': LucideIcons.armchair300,
  'wifi': LucideIcons.wifi300,
  'water': LucideIcons.glassWater300,
  'cctv': LucideIcons.cctv300,
};
const Map<String, IconData> _more = {
  'covered': LucideIcons.warehouse300,
  'restaurant': LucideIcons.utensils300,
  'wheelchair': LucideIcons.accessibility300,
  'outdoor': LucideIcons.trees300,
};

/// Step 6: what drivers can use. All optional.
class AmenitiesScreen extends ConsumerWidget {
  const AmenitiesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reg = ref.watch(regProvider);
    final ctrl = ref.read(regProvider.notifier);
    final List<String> added = reg.amenities
        .where((id) => !_main.containsKey(id))
        .toList();
    return StepLayout(
      step: 6,
      title: 'What can drivers use here?',
      description: 'Pick any you have. Nothing here? Just continue.',
      onNext: () => leave(context, ref, '/review'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PickGrid(
            children: [
              for (final MapEntry<String, IconData> a in _main.entries)
                PickCard(
                  title: kAmenityLabels[a.key]!,
                  icon: a.value,
                  selected: reg.amenities.contains(a.key),
                  onTap: () => ctrl.toggleAmenity(a.key),
                ),
            ],
          ),
          if (added.isNotEmpty) ...[
            const SizedBox(height: 14),
            _Added(ids: added, onRemove: ctrl.toggleAmenity),
          ],
          const SizedBox(height: 14),
          PbPressable(
            onTap: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              backgroundColor: PbColors.cream,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(PbRadii.sheetTop),
                ),
              ),
              builder: (_) => const _MoreSheet(),
            ),
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 54),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: PbColors.backdrop,
                borderRadius: BorderRadius.circular(PbRadii.button),
              ),
              child: Text(
                'Add something else',
                style: PbText.input.copyWith(fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Things picked in the sheet, each with a cross to take it away.
class _Added extends StatelessWidget {
  const _Added({required this.ids, required this.onRemove});

  final List<String> ids;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final String id in ids)
        Semantics(
          button: true,
          label: 'Remove ${kAmenityLabels[id] ?? id}',
          excludeSemantics: true,
          child: PbPressable(
            onTap: () => onRemove(id),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 11, 12, 11),
              decoration: BoxDecoration(
                color: PbColors.mintTint,
                borderRadius: BorderRadius.circular(PbRadii.chip),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      kAmenityLabels[id] ?? id,
                      style: PbText.chip.copyWith(
                        fontSize: 15,
                        color: PbColors.mintInk,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(LucideIcons.x300, size: 17, color: PbColors.mintInk),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

class _MoreSheet extends ConsumerStatefulWidget {
  const _MoreSheet();

  @override
  ConsumerState<_MoreSheet> createState() => _MoreSheetState();
}

class _MoreSheetState extends ConsumerState<_MoreSheet> {
  String _text = '';
  String? _error;

  /// A new key gives an empty box after adding.
  int _round = 0;

  /// false = there is something in the box that can't be added.
  bool _add() {
    final String value = _text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (value.isEmpty) return true;
    // Real words only; the team reads these before drivers see them. (H10)
    if (!nameOk(value)) {
      setState(() => _error = 'Use at least 3 letters, like "Tea stall".');
      return false;
    }
    final Iterable<String> taken = [
      ...ref.read(regProvider).amenities,
      ...kAmenityLabels.keys,
      ...kAmenityLabels.values,
    ];
    if (taken.any((s) => s.toLowerCase() == value.toLowerCase())) {
      setState(() => _error = "That's already on the list.");
      return false;
    }
    ref.read(regProvider.notifier).toggleAmenity(value);
    setState(() {
      _text = '';
      _error = null;
      _round++;
    });
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final reg = ref.watch(regProvider);
    final ctrl = ref.read(regProvider.notifier);
    final List<String> own = reg.amenities
        .where((id) => !kAmenityLabels.containsKey(id))
        .toList();
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PbSheetHandle(),
              const SizedBox(height: 22),
              Text(
                'Add something else',
                style: PbText.h1.copyWith(fontSize: 27),
              ),
              const SizedBox(height: 18),
              for (final MapEntry<String, IconData> a in _more.entries) ...[
                PickRow(
                  icon: a.value,
                  title: kAmenityLabels[a.key]!,
                  selected: reg.amenities.contains(a.key),
                  onTap: () => ctrl.toggleAmenity(a.key),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 14),
              StepField(
                key: ValueKey(_round),
                label: 'Something of your own',
                initial: '',
                hint: 'Like: Tea stall',
                helper: 'We read this before drivers see it.',
                error: _error,
                maxLength: 30,
                capitalization: TextCapitalization.sentences,
                onChanged: (v) => setState(() {
                  _text = v;
                  _error = null;
                }),
                onDone: _add,
              ),
              if (own.isNotEmpty) ...[
                const SizedBox(height: 14),
                _Added(ids: own, onRemove: ctrl.toggleAmenity),
              ],
              const SizedBox(height: 20),
              PbButton(
                label: _text.trim().isEmpty ? 'Done' : 'Add and close',
                onPressed: () {
                  if (_add()) Navigator.of(context).pop();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
