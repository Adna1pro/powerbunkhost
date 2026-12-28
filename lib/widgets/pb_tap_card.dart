import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// A card that looks and feels like a button: a thick lower edge at rest;
/// while touched it sinks onto that edge and turns mint.
///
/// The builder gets `lit` (touched or selected) and `pressed`, so the
/// content can change with it.
class PbTapCard extends StatelessWidget {
  const PbTapCard({
    super.key,
    required this.onTap,
    required this.builder,
    this.selected = false,
    this.radius = 18,
    this.padding = const EdgeInsets.all(12),
  });

  /// null = a plain card that doesn't react.
  final VoidCallback? onTap;
  final Widget Function(BuildContext context, bool lit, bool pressed) builder;
  final bool selected;
  final double radius;
  final EdgeInsets padding;

  static const double _edge = 3;

  @override
  Widget build(BuildContext context) {
    return PbPressable.builder(
      onTap: onTap,
      builder: (context, pressed) {
        final bool lit = pressed || selected;
        return Padding(
          padding: const EdgeInsets.only(bottom: _edge), // room for the edge
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOut,
            transform: Matrix4.translationValues(0, pressed ? _edge : 0, 0),
            padding: padding,
            decoration: BoxDecoration(
              color: lit ? PbColors.mintTint : PbColors.white,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: lit ? PbColors.brand : PbColors.cardEdge,
                width: 1.5,
              ),
              boxShadow: onTap == null
                  ? null
                  : [
                      BoxShadow(
                        color: selected ? PbColors.brand : PbColors.cardEdge,
                        offset: Offset(0, pressed ? 0 : _edge),
                      ),
                    ],
            ),
            child: builder(context, lit, pressed),
          ),
        );
      },
    );
  }
}

/// The square mint tile that carries a row's icon; filled while [lit].
class PbIconTile extends StatelessWidget {
  const PbIconTile(this.icon, {super.key, this.lit = false, this.size = 44});

  final IconData icon;
  final bool lit;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 120),
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: lit ? PbColors.brand : PbColors.mintTint,
      borderRadius: BorderRadius.circular(size * 0.32),
    ),
    child: Icon(
      icon,
      size: size * 0.48,
      color: lit ? PbColors.onBrand : PbColors.mintInk,
    ),
  );
}

/// The round arrow at the end of a tappable card. [filled] is the strong
/// version for the charger list. It moves forward while pressed.
class PbArrow extends StatelessWidget {
  const PbArrow({super.key, this.pressed = false, this.filled = false});

  final bool pressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final bool on = filled || pressed;
    final double size = filled ? 32 : 28;
    return AnimatedSlide(
      duration: const Duration(milliseconds: 120),
      offset: Offset(pressed ? 0.1 : 0, 0),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: on ? PbColors.brand : PbColors.backdrop,
          shape: BoxShape.circle,
        ),
        child: Icon(
          LucideIcons.chevronRight,
          size: filled ? 18 : 16,
          color: on ? PbColors.onBrand : PbColors.ink,
        ),
      ),
    );
  }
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
          PbIconTile(icon, lit: lit, size: 42),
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
