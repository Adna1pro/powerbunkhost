import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/widgets/pb_tip.dart';
import '../models/models.dart';
import '../router.dart';
import '../state/registration_controller.dart';
import '../widgets/step_layout.dart';

/// Step 3 for a host who doesn't know what they have.
class UnknownScreen extends ConsumerWidget {
  const UnknownScreen({super.key, required this.index});

  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chargers = ref.watch(regProvider).chargers;
    final bool socket =
        index < chargers.length && chargers[index].p1 == Phase1Charger.socket;
    return StepLayout(
      step: 3,
      title: "That's okay",
      description: "You can carry on and come back to this before you send it.",
      onNext: () {
        ref.read(regProvider.notifier).markSeen(index);
        goCompat(context, ref, index + 1);
      },
      child: Column(
        children: [
          PbTip(
            socket
                ? 'A 16A socket is bigger, with thicker holes. If a plug for '
                      'an AC or a geyser fits, it is 16A.'
                : 'Look for a sticker on the side or back of the charger. The '
                      'number before "kW" is its power.',
            icon: LucideIcons.lightbulb300,
          ),
          const SizedBox(height: 12),
          const PbTip(
            'Still not sure? Ask the electrician who fitted it, or write to '
            'us from Support.',
            icon: LucideIcons.messageCircle300,
          ),
        ],
      ),
    );
  }
}
