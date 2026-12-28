import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// A plain card you can tap: no outline, a soft shadow. While touched it
/// turns pale mint and sinks a little; it stays mint while [selected].
///
/// The builder gets `lit` (touched or selected) and `pressed`, so the
/// content can change with it.
class PbTapCard extends StatelessWidget {
  const PbTapCard({
    super.key,
    required this.onTap,
    required this.builder,
    this.selected = false,
    this.radius = 20,
    this.padding = const EdgeInsets.all(13),
  });

  /// null = a plain card that doesn't react.
  final VoidCallback? onTap;
  final Widget Function(BuildContext context, bool lit, bool pressed) builder;
  final bool selected;
  final double radius;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return PbPressable.builder(
      onTap: onTap,
      builder: (context, pressed) {
        final bool lit = pressed || selected;
        return AnimatedScale(
          scale: pressed ? 0.985 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            padding: padding,
            decoration: BoxDecoration(
              color: lit ? PbColors.mintTint : PbColors.white,
              borderRadius: BorderRadius.circular(radius),
              boxShadow: PbColors.cardShadow,
            ),
            child: builder(context, lit, pressed),
          ),
        );
      },
    );
  }
}

/// The square tile that carries a row's icon. Neutral, or pale mint when
/// [accent] is set (Powerbunk chargers, so they stand out in a list).
class PbIconTile extends StatelessWidget {
  const PbIconTile(
    this.icon, {
    super.key,
    this.accent = false,
    this.lit = false,
    this.size = 42,
  });

  final IconData icon;
  final bool accent;

  /// Its card is mint right now, so the tile turns to the card colour.
  final bool lit;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: lit
          ? PbColors.white
          : (accent ? PbColors.mintTint : PbColors.backdrop),
      borderRadius: BorderRadius.circular(size * 0.31),
    ),
    child: Icon(
      icon,
      size: size * 0.45,
      color: accent ? PbColors.mintInk : PbColors.muted,
    ),
  );
}

/// The arrow at the end of a tappable card. It moves forward while pressed.
class PbArrow extends StatelessWidget {
  const PbArrow({super.key, this.pressed = false});

  final bool pressed;

  @override
  Widget build(BuildContext context) => AnimatedSlide(
    duration: const Duration(milliseconds: 120),
    offset: Offset(pressed ? 0.15 : 0, 0),
    child: Icon(
      LucideIcons.chevronRight300,
      size: 19,
      color: pressed ? PbColors.mintInk : PbColors.muted,
    ),
  );
}

/// Icon, title, optional second line and an arrow: the standard menu row.
class PbMenuCard extends StatelessWidget {
  const PbMenuCard({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.detail,
  });

  final IconData icon;
  final String label;
  final String? detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    child: PbTapCard(
      onTap: onTap,
      radius: PbRadii.field,
      builder: (context, lit, pressed) => Row(
        children: [
          PbIconTile(icon, lit: lit),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: PbText.input.copyWith(fontSize: 16)),
                if (detail != null)
                  Text(
                    detail!,
                    style: PbText.bodySmall.copyWith(fontSize: 13.5),
                  ),
              ],
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 8),
            PbArrow(pressed: pressed),
          ],
        ],
      ),
    ),
  );
}
