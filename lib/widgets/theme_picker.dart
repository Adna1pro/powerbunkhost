import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/theme_controller.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:provider/provider.dart';

/// Light / Dark / System switch. "System" follows the phone's setting.
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeController theme = context.watch<ThemeController>();

    Widget pill(ThemeMode m, String label, IconData icon) {
      final bool on = m == theme.mode;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: '$label theme',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              theme.setMode(m);
            },
            child: AnimatedContainer(
              duration: PbMotion.quick,
              curve: PbMotion.curve,
              height: 52,
              decoration: BoxDecoration(
                color: on ? PbColors.brand : PbColors.white,
                borderRadius: BorderRadius.circular(PbRadii.chip),
                border: Border.all(color: on ? PbColors.brand : PbColors.line),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 17,
                    color: on ? PbColors.onBrand : PbColors.ink,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: on ? PbColors.onBrand : PbColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        pill(ThemeMode.light, 'Light', LucideIcons.sun),
        const SizedBox(width: 10),
        pill(ThemeMode.dark, 'Dark', LucideIcons.moon),
        const SizedBox(width: 10),
        pill(ThemeMode.system, 'System', LucideIcons.smartphone),
      ],
    );
  }
}
