import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import '../../../core/config/charger_config.dart';
import '../models/models.dart';
import '../router.dart';
import '../state/gun_actions.dart';
import '../state/registration_controller.dart';
import '../widgets/charger_summary_card.dart';
import '../widgets/guns_section.dart';
import '../widgets/step_layout.dart';

/// Step 2: the socket, power or plug, how many cables, and the serial.
class CompatScreen extends ConsumerWidget {
  const CompatScreen({super.key, required this.index});

  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reg = ref.watch(regProvider);
    if (index >= reg.chargers.length) return const SizedBox.shrink();
    final Charger c = reg.chargers[index];
    final ctrl = ref.read(regProvider.notifier);
    final bool isSocket = c.p1 == Phase1Charger.socket;
    final bool isDc = c.p1 == Phase1Charger.dc;
    final bool pend = pending(c);
    final bool other = c.conn.contains('other');

    final String? missing = pend
        ? null
        : c.cat == null
        ? (isSocket ? 'Pick your socket.' : 'Pick how powerful it is.')
        : !isSocket && c.conn.isEmpty
        ? 'Pick your plug.'
        : !isSocket && !connectorComplete(c)
        ? 'Type the name of your plug.'
        : gunsAndSerialMissing(c);

    Widget cat(ChargerCat value, String title, String detail, IconData icon) =>
        PickCard(
          title: title,
          detail: detail,
          icon: icon,
          selected: c.cat == value,
          onTap: () => ctrl.setCat(index, value),
        );
    Widget plug(String id, String title, String detail, {bool photo = false}) =>
        PickCard(
          title: title,
          detail: detail,
          image: photo ? 'assets/images/conn_$id.png' : null,
          imageHeight: 84,
          icon: LucideIcons.plug300,
          selected: c.conn.contains(id),
          onTap: () => ctrl.toggleConnector(index, id),
        );

    return StepLayout(
      step: 2,
      title: isSocket
          ? 'Which socket do you have?'
          : isDc
          ? 'Tell us about your charger'
          : 'Which plug do you have?',
      description: isSocket
          ? 'Look at the socket on your wall.'
          : isDc
          ? 'The power is on the sticker on your charger.'
          : 'Look at the end of your charging cable.',
      missing: missing,
      onNext: missing == null ? () => goCompatNext(context, ref, index) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (reg.chargers.length > 1) ...[
            Text(
              'Charger ${index + 1} · ${chargerTypeLabel(c)}',
              style: PbText.input,
            ),
            const SizedBox(height: 16),
          ],
          if (isSocket)
            PickGrid(
              children: [
                cat(
                  ChargerCat.socket6a,
                  '6A socket',
                  'The small one, for a fan or a phone',
                  LucideIcons.plug300,
                ),
                cat(
                  ChargerCat.socket16a,
                  '16A socket',
                  'The big one, for an AC or a geyser',
                  LucideIcons.plugZap300,
                ),
              ],
            ),
          if (isDc) ...[
            const StepHeading('How powerful is your charger?'),
            PickGrid(
              children: [
                cat(
                  ChargerCat.dcStandard,
                  '15 to 30 kW',
                  'Standard',
                  LucideIcons.zap300,
                ),
                cat(
                  ChargerCat.dcFast,
                  '30 to 60 kW',
                  'Fast',
                  LucideIcons.zap300,
                ),
                cat(
                  ChargerCat.dcSuper,
                  '60 to 120 kW',
                  'Very fast',
                  LucideIcons.zap300,
                ),
                cat(
                  ChargerCat.dcUltra,
                  '120 kW or more',
                  'Fastest',
                  LucideIcons.zap300,
                ),
              ],
            ),
          ],
          if (isSocket || isDc) ...[
            const SizedBox(height: 10),
            PickRow(
              icon: LucideIcons.circleQuestionMark300,
              title: "I'm not sure, help me",
              selected: pend,
              onTap: () => ctrl.markUnknown(index),
            ),
          ],
          if (!isSocket && !pend) ...[
            if (isDc) ...[
              const SizedBox(height: 26),
              const StepHeading(
                'Which plugs does it have?',
                hint: 'Pick all that it has.',
              ),
            ],
            PickGrid(
              children: isDc || ChargerConfig.isDc(c.cat)
                  ? [
                      plug('ccs2', 'CCS2', 'Most new cars'),
                      plug('chademo', 'CHAdeMO', 'Some older cars'),
                      plug('gbt', 'GB/T', 'A few imported cars'),
                    ]
                  : [
                      plug('type2', 'Type 2', '7 holes', photo: true),
                      plug('type1', 'Type 1', '5 holes', photo: true),
                    ],
            ),
            const SizedBox(height: 10),
            PickRow(
              icon: LucideIcons.plus300,
              title: 'Mine is a different one',
              selected: other,
              onTap: () => ctrl.toggleConnector(index, 'other'),
            ),
            AnimatedSize(
              duration: PbMotion.card,
              curve: PbMotion.curve,
              alignment: Alignment.topCenter,
              child: other
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: StepField(
                        key: ValueKey('other_connector_${c.id}'),
                        label: 'What is it called?',
                        initial: c.otherConnector,
                        hint: 'Name on the cable',
                        error:
                            c.otherConnector.trim().isEmpty ||
                                connectorComplete(c)
                            ? null
                            : 'Use at least 3 characters.',
                        maxLength: 40,
                        capitalization: TextCapitalization.sentences,
                        onChanged: (v) => ctrl.setOtherConnector(index, v),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
            const SizedBox(height: 10),
            PickRow(
              icon: LucideIcons.circleQuestionMark300,
              title: "I'm not sure, help me",
              detail: c.conn.contains('idk')
                  ? "No problem. We'll check it with you."
                  : null,
              selected: c.conn.contains('idk'),
              onTap: () => ctrl.toggleConnector(index, 'idk'),
            ),
          ],
          GunsSection(index: index),
        ],
      ),
    );
  }
}
