import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_tip.dart';
import '../../../core/config/charger_config.dart';
import '../models/models.dart';
import '../router.dart';
import '../state/registration_controller.dart';
import '../widgets/charger_summary_card.dart';
import '../widgets/step_layout.dart';

/// Step 3: the price of one unit, inside the range for this charger.
class PriceScreen extends ConsumerStatefulWidget {
  const PriceScreen({super.key, required this.index});

  final int index;

  @override
  ConsumerState<PriceScreen> createState() => _PriceState();
}

class _PriceState extends ConsumerState<PriceScreen> {
  /// null = not touched yet: show the saved or the suggested price.
  int? _picked;

  // ₹ is not in Plus Jakarta Sans on every phone.
  static const List<String> _rupeeFonts = ['Roboto', 'Noto Sans'];

  @override
  Widget build(BuildContext context) {
    final reg = ref.watch(regProvider);
    final int i = widget.index;
    if (i >= reg.chargers.length || reg.chargers[i].cat == null) {
      return const SizedBox.shrink();
    }
    final Charger c = reg.chargers[i];
    final ChargerSpec spec = ChargerConfig.of(c.cat!);
    final int price = (_picked ?? c.price ?? spec.def).clamp(
      spec.min,
      spec.max,
    );
    void set(int v) => setState(() => _picked = v);

    final bool socket =
        c.cat == ChargerCat.socket6a || c.cat == ChargerCat.socket16a;
    final int units = socket ? 3 : 30;
    final TextStyle ends = PbText.bodySmall.copyWith(
      fontWeight: FontWeight.w500,
      fontFamilyFallback: _rupeeFonts,
    );

    return StepLayout(
      step: 3,
      title: 'Set your price',
      description: 'What a driver pays you for each unit of power.',
      onNext: () {
        ref.read(regProvider.notifier).setPrice(i, price);
        goPrice(context, ref, i + 1);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (reg.chargers.length > 1) ...[
            Text(
              'Charger ${i + 1} · ${chargerTypeLabel(c)}',
              style: PbText.input,
            ),
            const SizedBox(height: 16),
          ],
          StepCard(
            padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
            child: Column(
              children: [
                Row(
                  children: [
                    RoundStepButton(
                      icon: LucideIcons.minus300,
                      label: 'One rupee less',
                      onTap: price > spec.min ? () => set(price - 1) : null,
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '₹$price',
                              style: PbText.h1.copyWith(
                                fontSize: 54,
                                fontFamilyFallback: _rupeeFonts,
                              ),
                            ),
                          ),
                          Text(
                            'for 1 unit (kWh)',
                            textAlign: TextAlign.center,
                            style: ends,
                          ),
                        ],
                      ),
                    ),
                    RoundStepButton(
                      icon: LucideIcons.plus300,
                      label: 'One rupee more',
                      onTap: price < spec.max ? () => set(price + 1) : null,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 6,
                    activeTrackColor: PbColors.brand,
                    inactiveTrackColor: PbColors.backdrop,
                    thumbColor: PbColors.brand,
                    overlayColor: PbColors.brand.withValues(alpha: 0.10),
                    activeTickMarkColor: Colors.transparent,
                    inactiveTickMarkColor: Colors.transparent,
                    thumbShape: const RoundSliderThumbShape(
                      enabledThumbRadius: 12,
                    ),
                  ),
                  child: Slider(
                    min: spec.min.toDouble(),
                    max: spec.max.toDouble(),
                    divisions: spec.max - spec.min,
                    value: price.toDouble(),
                    semanticFormatterCallback: (v) => '${v.round()} rupees',
                    onChanged: (v) => set(v.round()),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('₹${spec.min}', style: ends),
                    Text('₹${spec.max}', style: ends),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          StepCard(
            child: Row(
              children: [
                Icon(LucideIcons.wallet300, size: 22, color: PbColors.muted),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    '${socket ? 'A scooter' : 'A car'} that takes $units units '
                    'pays ₹${units * price}',
                    style: PbText.input.copyWith(
                      fontSize: 16,
                      height: 1.35,
                      fontFamilyFallback: _rupeeFonts,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          PbTip(
            'We suggest ₹${spec.def} for this charger. You can change your '
            'price any time.',
            icon: LucideIcons.lightbulb300,
          ),
        ],
      ),
    );
  }
}
