import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../models/models.dart';
import '../router.dart';
import '../state/registration_controller.dart';
import '../widgets/step_layout.dart';

/// Step 4: at set times, or whenever the host is free.
class AvailabilityScreen extends ConsumerWidget {
  const AvailabilityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final common = ref.watch(regProvider).common;
    final ctrl = ref.read(regProvider.notifier);
    void pick(AvMode m) => ctrl.setAvailability(common.copyWith(mode: m));
    return StepLayout(
      step: 4,
      title: 'When can drivers come?',
      description: 'Pick what suits you. You can change it later.',
      missing: 'Pick one to continue.',
      onNext: common.mode == AvMode.none ? null : () => goAvail(context, ref),
      child: Column(
        children: [
          PickRow(
            large: true,
            icon: LucideIcons.calendar300,
            title: 'At set times',
            detail: 'Choose your days and hours',
            selected: common.mode == AvMode.set,
            onTap: () => pick(AvMode.set),
          ),
          const SizedBox(height: 12),
          PickRow(
            large: true,
            icon: LucideIcons.messageCircle300,
            title: "When I'm free",
            detail: 'Drivers ask first. You say yes or no.',
            selected: common.mode == AvMode.flex,
            onTap: () => pick(AvMode.flex),
          ),
        ],
      ),
    );
  }
}
