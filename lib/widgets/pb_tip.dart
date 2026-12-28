import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';

/// A quiet box with an icon and one or two plain sentences.
class PbTip extends StatelessWidget {
  const PbTip(this.text, {super.key, this.icon = LucideIcons.info300});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: BoxDecoration(
      color: PbColors.backdrop,
      borderRadius: BorderRadius.circular(PbRadii.field),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: PbColors.muted),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: PbText.bodySmall.copyWith(
              color: PbColors.ink,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    ),
  );
}
