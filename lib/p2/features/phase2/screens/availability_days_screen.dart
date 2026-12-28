import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/models.dart';
import '../router.dart';
import '../state/registration_controller.dart';
import '../widgets/availability_editor.dart';
import '../widgets/customise_availability.dart';
import '../widgets/step_layout.dart';

/// Step 5, second part: the days and hours.
class AvailabilityDaysScreen extends ConsumerWidget {
  const AvailabilityDaysScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final common = ref.watch(regProvider).common;
    final ctrl = ref.read(regProvider.notifier);
    return StepLayout(
      step: 5,
      title: 'Which days and hours?',
      description: 'Drivers can only come in these times.',
      missing: common.days.isEmpty
          ? 'Pick at least one day.'
          : "Start and end time can't be the same.",
      onNext: common.valid ? () => leave(context, ref, '/amen') : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AvailabilityEditor(
            value: common,
            onChanged: (a) =>
                ctrl.setAvailability(a.copyWith(mode: AvMode.set)),
          ),
          const CustomiseList(),
        ],
      ),
    );
  }
}
