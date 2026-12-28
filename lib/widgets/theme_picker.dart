import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/theme_controller.dart';
import 'package:provider/provider.dart';
import 'package:powerbunkhost/widgets/pb_slide_tabs.dart';

/// Light / Dark / System switch. "System" follows the phone's setting.
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeController theme = context.watch<ThemeController>();

    const List<ThemeMode> modes = [
      ThemeMode.light,
      ThemeMode.dark,
      ThemeMode.system,
    ];
    return PbSlideTabs(
      index: modes.indexOf(theme.mode),
      onChanged: (i) => theme.setMode(modes[i]),
      tabs: const [
        PbSlideTab('Light', icon: LucideIcons.sun300),
        PbSlideTab('Dark', icon: LucideIcons.moon300),
        PbSlideTab('System', icon: LucideIcons.smartphone300),
      ],
    );
  }
}
