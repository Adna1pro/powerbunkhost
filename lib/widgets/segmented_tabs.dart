import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';

/// Two-option pill switch with a sliding ink thumb (User / Host).
class SegmentedTabs extends StatelessWidget {
  const SegmentedTabs({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onChanged,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final int count = labels.length;
    // Alignment runs from -1 (left) to 1 (right).
    final double x = count <= 1 ? 0 : -1 + 2 * selectedIndex / (count - 1);

    return Container(
      margin: const EdgeInsets.only(top: 2, bottom: 16),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: PbColors.ink.withAlpha(0x12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: SizedBox(
        height: 44,
        child: Stack(
          children: [
            AnimatedAlign(
              duration: PbMotion.slide,
              curve: PbMotion.curve,
              alignment: Alignment(x, 0),
              child: FractionallySizedBox(
                widthFactor: 1 / count,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: PbColors.brand,
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            Row(
              children: List.generate(count, (i) {
                final bool on = i == selectedIndex;
                return Expanded(
                  child: Semantics(
                    button: true,
                    selected: on,
                    label: labels[i],
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(i),
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: const Duration(milliseconds: 250),
                          style: PbText.tab.copyWith(
                            color: on ? PbColors.onBrand : PbColors.muted,
                          ),
                          child: Text(labels[i]),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}