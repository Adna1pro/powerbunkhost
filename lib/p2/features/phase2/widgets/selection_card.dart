// lib/features/phase2/widgets/selection_card.dart
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import '../../../core/theme/tokens.dart';

/// 26px tick: filled primary + white check when selected, empty ring otherwise.
class SelectTick extends StatelessWidget {
  final bool selected;
  const SelectTick(this.selected, {super.key});

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? Tk.primary : Colors.transparent,
          border: selected ? null : Border.all(color: Tk.inactive, width: 1.5),
        ),
        child: selected ? Icon(Icons.check, size: 16, color: PbColors.onBrand) : null,
      );
}

BoxDecoration selectionDecoration(bool selected) => BoxDecoration(
      color: selected ? Tk.primary.withValues(alpha: 0.045) : Tk.surface,
      borderRadius: BorderRadius.circular(Tk.rCard),
      border: Border.all(color: selected ? Tk.primary : Tk.border, width: 1.5),
    );

class SelectionCard extends StatelessWidget {
  final Widget image;
  final String title;
  final String? sub;
  final bool selected;
  final VoidCallback onTap;

  const SelectionCard({
    super.key,
    required this.image,
    required this.title,
    this.sub,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: selectionDecoration(selected),
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: Stack(children: [
          Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(height: 86, width: double.infinity, child: Center(child: image)),
            const SizedBox(height: 10),
            Text(title, style: Ts.cardTitle, textAlign: TextAlign.center),
            if (sub != null) Text(sub!, style: Ts.hint, textAlign: TextAlign.center),
          ]),
          Positioned(top: 0, right: 0, child: SelectTick(selected)),
        ]),
      ),
    );
  }
}
