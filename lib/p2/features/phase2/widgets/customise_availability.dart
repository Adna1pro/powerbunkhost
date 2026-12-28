// lib/features/phase2/widgets/customise_availability.dart
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/models.dart';
import '../state/registration_controller.dart';
import 'availability_editor.dart';
import 'charger_summary_card.dart';

/// Per-charger schedule overrides. Renders nothing when there is only one charger.
class CustomiseList extends ConsumerWidget {
  const CustomiseList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reg = ref.watch(regProvider);
    if (reg.chargers.length < 2) return const SizedBox.shrink();

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 24),
      Text('Different hours for one charger?', style: avText(18, weight: FontWeight.w600)),
      const SizedBox(height: 12),
      for (var i = 0; i < reg.chargers.length; i++) ...[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: PbColors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: avBorder, width: 1),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Charger ${i + 1} · ${chargerTypeLabel(reg.chargers[i])}',
                style: avText(16, weight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(
              reg.chargers[i].override == null
                  ? 'Same hours as above'
                  : availSummary(reg.chargers[i].override!),
              style: avText(14.5, color: avMuted),
            ),
            const SizedBox(height: 4),
            TextButton(
              child: Text('Change its hours', style: avText(15, color: avPurple, weight: FontWeight.w500)),
              onPressed: () => _open(context, ref, i),
            ),
          ]),
        ),
        const SizedBox(height: 12),
      ],
    ]);
  }

  void _open(BuildContext context, WidgetRef ref, int i) {
    final reg = ref.read(regProvider);
    final ctrl = ref.read(regProvider.notifier);
    final common = reg.common;
    final allowed = common.mode == AvMode.set ? common.days : null;
    var start = (reg.chargers[i].override ?? common).copyWith(mode: AvMode.set);
    if (allowed != null) start = start.copyWith(days: start.days.intersection(allowed));

    showModalBottomSheet<void>(
      context: context, isScrollControlled: true, backgroundColor: PbColors.sheet,
      builder: (context) => SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text('Hours of this charger', style: avText(24, weight: FontWeight.w600)), const SizedBox(height: 20),
        _OverrideSheet(
          start: start,
          allowed: allowed,
          onSave: (a) => ctrl.setOverride(i, a),
          onClear: () => ctrl.setOverride(i, null),
        ),
      ]))),
    );
  }
}

class _OverrideSheet extends StatefulWidget {
  final Availability start;
  final Set<int>? allowed;
  final ValueChanged<Availability> onSave;
  final VoidCallback onClear;
  const _OverrideSheet({
    required this.start,
    required this.allowed,
    required this.onSave,
    required this.onClear,
  });

  @override
  State<_OverrideSheet> createState() => _OverrideSheetState();
}

class _OverrideSheetState extends State<_OverrideSheet> {
  late Availability draft = widget.start;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      AvailabilityEditor(
        value: draft,
        allowedDays: widget.allowed,
        onChanged: (a) => setState(() => draft = a.copyWith(mode: AvMode.set)),
      ),
      const SizedBox(height: 20),
      PbButton(
        label: 'Save',
        onPressed: !draft.valid ? null : () {
          widget.onSave(draft);
          Navigator.pop(context);
        },
      ),
      const SizedBox(height: 4),
      TextButton(
        child: Text('Use the same hours', style: avText(15, color: avPurple, weight: FontWeight.w500)),
        onPressed: () {
          widget.onClear();
          Navigator.pop(context);
        },
      ),
    ]);
  }
}