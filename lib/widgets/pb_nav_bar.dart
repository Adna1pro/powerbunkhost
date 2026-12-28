// lib/widgets/pb_nav_bar.dart
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// Host / Charge bar. Flat white bar with a hairline on top, and a slim
/// brown indicator that slides under the active tab.
class PbNavBar extends StatelessWidget {
  const PbNavBar({super.key, required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  static const List<(IconData, String)> _items = [
    (LucideIcons.house300, 'Host'),
    (LucideIcons.mapPin300, 'Charge'),
  ];

  @override
  Widget build(BuildContext context) {
    final double bottom = MediaQuery.of(context).padding.bottom;

    return Container(
      padding: EdgeInsets.only(bottom: bottom),
      decoration: BoxDecoration(
        color: PbColors.white,
        border: Border(top: BorderSide(color: PbColors.line)),
      ),
      child: SizedBox(
        height: 64,
        child: Stack(
          children: [
            // Sliding indicator: x goes -1 for the first tab, 1 for the second.
            AnimatedAlign(
              duration: PbMotion.slide,
              curve: PbMotion.curve,
              alignment: Alignment(index == 0 ? -1.0 : 1.0, 0),
              child: FractionallySizedBox(
                widthFactor: 1 / _items.length,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Container(
                    width: 32,
                    height: 3,
                    decoration: BoxDecoration(
                      color: PbColors.brand,
                      borderRadius:
                      const BorderRadius.vertical(bottom: Radius.circular(3)),
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: List.generate(_items.length, (i) {
                final bool on = i == index;
                final (IconData icon, String label) = _items[i];
                return Expanded(
                  child: Semantics(
                    button: true,
                    selected: on,
                    label: label,
                    child: PbPressable(
                      onTap: () => onChanged(i),
                      child: TweenAnimationBuilder<Color?>(
                        tween: ColorTween(
                          end: on ? PbColors.ink : PbColors.muted,
                        ),
                        duration: PbMotion.quick,
                        builder: (context, c, _) => Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(icon, size: 24, color: c),
                            const SizedBox(height: 4),
                            Text(
                              label,
                              style: TextStyle(
                                fontFamily: PbText.family,
                                fontSize: 12,
                                fontWeight:
                                on ? FontWeight.w600 : FontWeight.w500,
                                color: c,
                              ),
                            ),
                          ],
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