import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/selection_card.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// Compact thumbnail row for charger types (Wallbox, Portable, Not sure).
/// Pass [imageAsset] for a photo, or [thumb] for a custom tile.
class OptionRow extends StatelessWidget {
  const OptionRow({
    super.key,
    this.imageAsset,
    this.thumb,
    this.imageAlignment = Alignment.center,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  }) : assert(imageAsset != null || thumb != null);

  final String? imageAsset;
  final Widget? thumb;

  /// Which part of the photo stays visible when it is cropped.
  final Alignment imageAlignment;

  final String title;
  final String description;
  final bool selected;
  final VoidCallback onTap;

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
          margin: const EdgeInsets.only(top: 12),
          padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
          decoration: BoxDecoration(
            color: PbColors.white,
            borderRadius: BorderRadius.circular(PbRadii.row),
            border: Border.all(
              color: selected ? PbColors.blue : Colors.transparent,
              width: 2,
            ),
            boxShadow: [
              BoxShadow(color: PbColors.line, spreadRadius: 1),
            ],
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(PbRadii.thumb),
                child: SizedBox(
                  width: 76,
                  height: 76,
                  child: thumb ??
                      ColoredBox(
                        color: PbColors.line,
                        child: Image.asset(
                          imageAsset!,
                          fit: BoxFit.cover,
                          alignment: imageAlignment,
                          errorBuilder: (_, __, ___) =>
                          const SizedBox.shrink(),
                        ),
                      ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: PbText.cardTitle.copyWith(fontSize: 16.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: PbText.bodySmall.copyWith(
                        fontSize: 13.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              PbCheckCircle(selected: selected),
            ],
          ),
        ),
      ),
    );
  }
}

/// Yellow "?" tile used for the "I'm not sure" option.
class UnsureThumb extends StatelessWidget {
  const UnsureThumb({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: PbColors.cream,
      child: Center(
        child: Container(
          width: 58,
          height: 58,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: PbColors.orangeTint,
            shape: BoxShape.circle,
          ),
          child: Text(
            '?',
            style: TextStyle(
              fontFamily: PbText.family,
              fontSize: 34,
              fontWeight: FontWeight.w600,
              color: PbColors.indigo,
              height: 1.1,
            ),
          ),
        ),
      ),
    );
  }
}

/// Yellow lightning-bolt tile used for the "DC Fast Charger" option.
class DcFastThumb extends StatelessWidget {
  const DcFastThumb({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: PbColors.cream,
      child: Center(
        child: Container(
          width: 58,
          height: 58,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: PbColors.orangeTint,
            shape: BoxShape.circle,
          ),
          child: Icon(LucideIcons.zap300, size: 30, color: PbColors.indigo),
        ),
      ),
    );
  }
}
