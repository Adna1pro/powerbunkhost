import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_motion.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// One side of a [PbSlideTabs] switch.
class PbSlideTab {
  const PbSlideTab(this.label, {this.icon, this.count = 0});

  final String label;
  final IconData? icon;

  /// Small number after the label; 0 hides it.
  final int count;
}

/// One full-width switch: a brown thumb slides under the tab you tap.
/// The whole half is tappable, and it lights up while touched.
class PbSlideTabs extends StatelessWidget {
  const PbSlideTabs({
    super.key,
    required this.tabs,
    required this.index,
    required this.onChanged,
  });

  final List<PbSlideTab> tabs;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final int n = tabs.length;
    final double x = n <= 1 ? 0 : -1 + 2 * index / (n - 1);
    return Container(
      height: 54,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: PbColors.track,
        borderRadius: BorderRadius.circular(PbRadii.chip),
        border: Border.all(color: PbColors.line),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedAlign(
            duration: pbReduceMotion(context)
                ? Duration.zero
                : const Duration(milliseconds: 340),
            curve: const Cubic(0.3, 1.25, 0.45, 1),
            alignment: Alignment(x, 0),
            child: FractionallySizedBox(
              widthFactor: 1 / n,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: PbColors.brand,
                  borderRadius: BorderRadius.circular(PbRadii.chip),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x40382516),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (int i = 0; i < n; i++)
                Expanded(child: _side(tabs[i], i == index, i)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _side(PbSlideTab t, bool on, int i) {
    final Color fg = on ? PbColors.onBrand : PbColors.ink;
    return Semantics(
      button: true,
      selected: on,
      label: t.count > 0 ? '${t.label}, ${t.count}' : t.label,
      excludeSemantics: true,
      onTap: () => onChanged(i),
      child: PbPressable.builder(
        onTap: () => onChanged(i),
        builder: (context, pressed) => AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: pressed && !on
                ? PbColors.mintTint
                : PbColors.mintTint.withValues(alpha: 0),
            borderRadius: BorderRadius.circular(PbRadii.chip),
          ),
          child: AnimatedScale(
            scale: pressed ? 0.95 : 1,
            duration: const Duration(milliseconds: 110),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (t.icon != null) ...[
                  Icon(t.icon, size: 17, color: fg),
                  const SizedBox(width: 7),
                ],
                Flexible(
                  child: AnimatedDefaultTextStyle(
                    duration: PbMotion.quick,
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                    child: Text(
                      t.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                if (t.count > 0) ...[
                  const SizedBox(width: 7),
                  Container(
                    constraints: const BoxConstraints(minWidth: 21),
                    height: 21,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: on ? PbColors.onBrand : PbColors.countBadge,
                      borderRadius: BorderRadius.circular(PbRadii.chip),
                    ),
                    child: Text(
                      '${t.count}',
                      style: TextStyle(
                        fontFamily: PbText.family,
                        fontSize: 11.5,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        color: on ? PbColors.brand : PbColors.ink,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
