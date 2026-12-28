import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import '../models/gun.dart';
import '../models/models.dart';
import '../state/gun_actions.dart';
import '../state/registration_controller.dart';
import 'step_layout.dart';

/// How many cables (or sockets) the charger has, and its serial number.
/// In the app a cable is called a gun: one [Gun] each, lettered A to D.
class GunsSection extends ConsumerWidget {
  const GunsSection({super.key, required this.index});

  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chargers = ref.watch(regProvider).chargers;
    if (index >= chargers.length) return const SizedBox.shrink();
    final Charger c = chargers[index];
    if (c.cat == null) return const SizedBox.shrink();
    final ctrl = ref.read(regProvider.notifier);
    final List<String> wanted = wantedConnectors(c);
    final bool socket = wanted.contains('socket');
    final bool full = c.guns.length >= maxGuns;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (c.guns.isNotEmpty) ...[
          const SizedBox(height: 18),
          StepCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  socket ? 'Sockets' : 'Charging cables',
                  style: PbText.input.copyWith(fontSize: 18),
                ),
                Text(
                  'How many can charge at once? Up to $maxGuns.',
                  style: PbText.bodySmall,
                ),
                for (final String w in wanted) ...[
                  const SizedBox(height: 14),
                  _Count(
                    label: wanted.length == 1
                        ? null
                        : gunConnectorLabel(c, Gun(id: '', connector: w)),
                    count: gunsOf(c, w),
                    onLess: gunsOf(c, w) > 1
                        ? () => ctrl.removeGunOf(index, w)
                        : null,
                    onMore: full ? null : () => ctrl.addGunOf(index, w),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 26),
        // Says when it can be skipped, so a grey button isn't a mystery. (H2)
        StepField(
          key: ValueKey('serial_${c.id}'),
          label: serialRequired(c)
              ? 'Serial number'
              : 'Serial number (you can skip this)',
          initial: c.serial,
          hint: 'Like: PB12345',
          helper: 'On the sticker on your charger.',
          maxLength: 40,
          capitalization: TextCapitalization.characters,
          onChanged: (v) => ctrl.setSerial(index, v),
        ),
      ],
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({
    required this.label,
    required this.count,
    required this.onLess,
    required this.onMore,
  });

  /// The plug, when there is more than one kind.
  final String? label;
  final int count;
  final VoidCallback? onLess;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (label != null)
        Expanded(
          child: Text(label!, style: PbText.input.copyWith(fontSize: 16)),
        ),
      RoundStepButton(
        icon: LucideIcons.minus300,
        label: 'One less',
        onTap: onLess,
      ),
      SizedBox(
        width: 56,
        child: Text(
          '$count',
          textAlign: TextAlign.center,
          style: PbText.input.copyWith(fontSize: 22),
        ),
      ),
      RoundStepButton(
        icon: LucideIcons.plus300,
        label: 'One more',
        onTap: onMore,
      ),
    ],
  );
}
