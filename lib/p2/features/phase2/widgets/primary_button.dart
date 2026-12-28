// lib/features/phase2/widgets/primary_button.dart
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import '../../../core/theme/tokens.dart';

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool enabled;
  final bool showArrow;

  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.enabled = true,
    this.showArrow = true,
  });

  @override
  Widget build(BuildContext context) {
    final on = enabled && onPressed != null;
    return Container(
      height: 56,
      decoration: BoxDecoration(
        gradient: on ? Tk.cta : null,
        color: on ? null : Tk.disabled,
        borderRadius: BorderRadius.circular(Tk.rPill),
        boxShadow: on
            ? [
                BoxShadow(
                  color: Tk.primary.withValues(alpha: 0.25),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(Tk.rPill),
          onTap: on ? onPressed : null,
          child: Center(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: Ts.cta),
              if (showArrow) ...[
                const SizedBox(width: 8),
                Icon(Icons.arrow_forward, color: PbColors.onBrand, size: 20),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
