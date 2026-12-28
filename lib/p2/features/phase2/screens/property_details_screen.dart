import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/assets/asset_registry.dart';
import '../models/models.dart' show kVehicleTypeLabels;
import '../router.dart';
import '../state/registration_controller.dart';
import '../widgets/step_layout.dart';

/// Step 1: the name of the place and what can park there.
class PropertyDetailsScreen extends ConsumerStatefulWidget {
  const PropertyDetailsScreen({super.key});

  @override
  ConsumerState<PropertyDetailsScreen> createState() => _State();
}

class _State extends ConsumerState<PropertyDetailsScreen> {
  final _vehicles = GlobalKey();

  /// Name typed: bring the vehicles into view once the keyboard is gone.
  Future<void> _showVehicles() async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    final target = _vehicles.currentContext;
    if (target != null && target.mounted) {
      await Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final reg = ref.watch(regProvider);
    final ctrl = ref.read(regProvider.notifier);
    final bool named = nameOk(reg.name);
    return StepLayout(
      step: 1,
      title: 'Tell us about your place',
      description: 'A few basics about where your charger is.',
      missing: named ? 'Pick at least one vehicle.' : null,
      onNext: named && reg.vehicles.isNotEmpty
          ? () {
              ctrl.markDraft();
              leave(context, ref, '/photos');
            }
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StepField(
            label: 'Name of the place',
            initial: reg.name,
            hint: 'Like: Green Leaf Cafe',
            helper: 'Your shop, building or street name works well.',
            error: reg.name.trim().isEmpty || named
                ? null
                : 'Use at least 3 characters.',
            maxLength: 50,
            capitalization: TextCapitalization.words,
            onChanged: ctrl.setName,
            onDone: _showVehicles,
          ),
          const SizedBox(height: 26),
          StepHeading(
            'What can park here?',
            key: _vehicles,
            hint: 'Pick all that fit.',
          ),
          PickGrid(
            children: [
              for (final MapEntry<String, String> v
                  in kVehicleTypeLabels.entries)
                PickCard(
                  title: v.value,
                  image: AssetRegistry.path('vehicle_${v.key}'),
                  selected: reg.vehicles.contains(v.key),
                  onTap: () => ctrl.toggleVehicle(v.key),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
