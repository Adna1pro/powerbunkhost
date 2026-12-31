import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// 44px white circle button (back, bell, profile).
class PbIconButton extends StatelessWidget {
  const PbIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.label,
    this.iconSize = 20,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String label;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: PbPressable(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: PbColors.white,
            shape: BoxShape.circle,
            boxShadow: PbColors.cardShadow,
          ),
          child: Icon(icon, size: iconSize, color: PbColors.indigo),
        ),
      ),
    );
  }
}

/// 56px header: back button on the left, [center] in the middle,
/// invisible spacer on the right to keep the middle balanced.
class PbHeader extends StatelessWidget {
  const PbHeader({super.key, this.onBack, this.center});

  /// null hides the back button (keeps its space).
  final VoidCallback? onBack;
  final Widget? center;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Row(
        children: [
          onBack == null
              ? const SizedBox(width: 44, height: 44)
              : PbIconButton(
            icon: LucideIcons.chevronLeft300,
            iconSize: 22,
            label: 'Back',
            onTap: onBack,
          ),
          // Shrinks with very large text instead of being cut off.
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: center ?? const SizedBox.shrink(),
              ),
            ),
          ),
          const SizedBox(width: 44, height: 44),
        ],
      ),
    );
  }
}