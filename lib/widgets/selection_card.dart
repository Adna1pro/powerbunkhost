import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// Large image card (Individual / Commercial, Home Socket / EV Charger).
/// Controlled widget: the parent owns [selected].
class SelectionCard extends StatelessWidget {
  const SelectionCard({
    super.key,
    required this.imageAsset,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
    this.imageHeight = 172,
    this.imageAlignment = Alignment.center,
  });

  final String imageAsset;
  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;

  /// 172 for property cards, 128 for the compact facility cards.
  final double imageHeight;

  /// Which part of the photo stays visible when it is cropped.
  final Alignment imageAlignment;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$title. $description',
      child: PbPressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: PbMotion.card,
          curve: Curves.easeOut,
          margin: const EdgeInsets.only(top: 16),
          transform: Matrix4.translationValues(0, selected ? -2 : 0, 0),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: PbColors.white,
            borderRadius: BorderRadius.circular(PbRadii.card),
            border: Border.all(
              color: selected ? PbColors.blue : Colors.transparent,
              width: 2,
            ),
            boxShadow: selected
                ? const [
              BoxShadow(
                color: Color(0x330A0A0A),
                blurRadius: 36,
                offset: Offset(0, 18),
                spreadRadius: -18,
              ),
            ]
                : [
              BoxShadow(color: PbColors.line, spreadRadius: 1),
              const BoxShadow(
                color: Color(0x8014101F),
                blurRadius: 30,
                offset: Offset(0, 14),
                spreadRadius: -22,
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: imageHeight,
                width: double.infinity,
                child: ColoredBox(
                  color: PbColors.line,
                  child: Image.asset(
                    imageAsset,
                    fit: BoxFit.cover,
                    alignment: imageAlignment,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 15, 18, 17),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: PbText.cardTitle),
                          const SizedBox(height: 3),
                          Text(description, style: PbText.bodySmall),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    PbCheckCircle(selected: selected),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 28px circle that fills blue with a white tick when selected.
class PbCheckCircle extends StatelessWidget {
  const PbCheckCircle({super.key, required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: PbMotion.card,
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? PbColors.blue : Colors.transparent,
        border: Border.all(
          color: selected ? PbColors.blue : PbColors.line,
          width: 2,
        ),
      ),
      child: AnimatedOpacity(
        duration: PbMotion.card,
        opacity: selected ? 1 : 0,
        child: Icon(LucideIcons.check300, size: 16, color: PbColors.onBrand),
      ),
    );
  }
}