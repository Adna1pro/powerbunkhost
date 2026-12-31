import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';
import 'package:powerbunkhost/widgets/pb_screen_layout.dart';
import 'package:powerbunkhost/widgets/pb_tap_card.dart';
import 'package:powerbunkhost/widgets/pb_text_field.dart';
import '../data/photo_store.dart';
import '../router.dart';

/// The shell of all steps: the same one the first three questions use, so
/// both halves feel like one flow. Without a photo step (2) there are six.
class StepLayout extends ConsumerWidget {
  const StepLayout({
    super.key,
    required this.step,
    required this.title,
    required this.description,
    required this.child,
    required this.onNext,
    this.label = 'Continue',
    this.loading = false,
    this.missing,
    this.scrollController,
  });

  final int step;
  final String title;
  final String description;
  final Widget child;

  /// null = the button is grey.
  final VoidCallback? onNext;
  final String label;
  final bool loading;

  /// What is still needed, shown above a grey button. (H2)
  final String? missing;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PbScreenLayout(
    step: step > 2 && ref.watch(photoStoreProvider) == null ? step - 1 : step,
    total: ref.watch(photoStoreProvider) == null ? 6 : 7,
    title: title,
    description: description,
    scrollController: scrollController,
    onBack: () => context.canPop() ? context.pop() : ref.read(exitProvider)(),
    cta: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onNext == null && !loading && missing != null) ...[
          Text(missing!, textAlign: TextAlign.center, style: PbText.bodySmall),
          const SizedBox(height: 10),
        ],
        PbButton(label: label, loading: loading, onPressed: onNext),
      ],
    ),
    child: Padding(padding: const EdgeInsets.only(top: 22), child: child),
  );
}

/// A small heading above a group of choices.
class StepHeading extends StatelessWidget {
  const StepHeading(this.title, {super.key, this.hint});

  final String title;
  final String? hint;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: PbText.input.copyWith(fontSize: 18)),
        if (hint != null) ...[
          const SizedBox(height: 2),
          Text(hint!, style: PbText.bodySmall),
        ],
      ],
    ),
  );
}

/// A plain card for content that isn't tapped as a whole.
class StepCard extends StatelessWidget {
  const StepCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: padding,
    decoration: BoxDecoration(
      color: PbColors.white,
      borderRadius: BorderRadius.circular(PbRadii.row),
      boxShadow: PbColors.cardShadow,
    ),
    child: child,
  );
}

/// The round tick on a picked card.
class PickTick extends StatelessWidget {
  const PickTick({super.key, required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: on ? 1 : 0,
    duration: PbMotion.quick,
    curve: PbMotion.curve,
    child: Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        color: PbColors.mintInk,
        shape: BoxShape.circle,
      ),
      child: Icon(LucideIcons.check, size: 14, color: PbColors.white),
    ),
  );
}

/// A choice in a two-column grid: picture or icon on top, words below.
class PickCard extends StatelessWidget {
  const PickCard({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.detail,
    this.image,
    this.icon,
    this.imageHeight = 64,
  });

  final String title;
  final String? detail;
  final bool selected;
  final VoidCallback onTap;

  /// Asset path. The pictures have a white background, so they sit on a
  /// white tile that also works in dark mode.
  final String? image;
  final IconData? icon;
  final double imageHeight;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: detail == null ? title : '$title, $detail',
    excludeSemantics: true,
    onTap: onTap,
    child: PbTapCard(
      onTap: onTap,
      selected: selected,
      radius: PbRadii.row,
      padding: const EdgeInsets.all(12),
      builder: (context, lit, pressed) => Stack(
        children: [
          SizedBox(
            width: double.infinity,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (image != null)
                  Container(
                    height: imageHeight + 12,
                    width: double.infinity,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(PbRadii.thumb),
                    ),
                    child: Image.asset(
                      image!,
                      fit: BoxFit.contain,
                      cacheHeight: 360,
                    ),
                  )
                else if (icon != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Icon(
                      icon,
                      size: 34,
                      color: selected ? PbColors.mintInk : PbColors.ink,
                    ),
                  ),
                const SizedBox(height: 8),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: PbText.input.copyWith(fontSize: 16, height: 1.25),
                ),
                if (detail != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    detail!,
                    textAlign: TextAlign.center,
                    style: PbText.bodySmall,
                  ),
                ],
              ],
            ),
          ),
          Positioned(top: 0, right: 0, child: PickTick(on: selected)),
        ],
      ),
    ),
  );
}

/// A full-width choice: icon, words, tick.
class PickRow extends StatelessWidget {
  const PickRow({
    super.key,
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
    this.detail,
    this.large = false,
  });

  final IconData icon;
  final String title;
  final String? detail;
  final bool selected;
  final VoidCallback onTap;

  /// Bigger words, for a step with only a few choices.
  final bool large;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: detail == null ? title : '$title, $detail',
    excludeSemantics: true,
    onTap: onTap,
    child: PbTapCard(
      onTap: onTap,
      selected: selected,
      radius: PbRadii.row,
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: large ? 20 : 15),
      builder: (context, lit, pressed) => Row(
        children: [
          if (large)
            PbIconTile(icon, accent: selected, lit: lit, size: 50)
          else
            Icon(icon, size: 22, color: PbColors.muted),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: large
                      ? PbText.cardTitle
                      : PbText.input.copyWith(fontSize: 16),
                ),
                if (detail != null)
                  Text(
                    detail!,
                    style: large
                        ? PbText.body.copyWith(height: 1.35)
                        : PbText.bodySmall,
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          PickTick(on: selected),
        ],
      ),
    ),
  );
}

/// Two equal columns, or one on a very narrow screen. Cards in a row share
/// the same height.
class PickGrid extends StatelessWidget {
  const PickGrid({super.key, required this.children});

  final List<Widget> children;

  static const double _gap = 10;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final int columns = box.maxWidth < 230 ? 1 : 2;
      return Column(
        children: [
          for (int i = 0; i < children.length; i += columns)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : _gap),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int j = i; j < i + columns; j++) ...[
                      if (j > i) const SizedBox(width: _gap),
                      Expanded(
                        child: j < children.length
                            ? children[j]
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// Round minus or plus button.
class RoundStepButton extends StatelessWidget {
  const RoundStepButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;

  /// null = at the end of the range.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: PbPressable(
      onTap: onTap,
      child: AnimatedOpacity(
        duration: PbMotion.quick,
        opacity: onTap == null ? 0.35 : 1,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: PbColors.backdrop,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 21, color: PbColors.ink),
        ),
      ),
    ),
  );
}

/// A text box with its name above it and one line of help or an error below.
class StepField extends StatefulWidget {
  const StepField({
    super.key,
    required this.label,
    required this.initial,
    required this.onChanged,
    this.hint,
    this.helper,
    this.error,
    this.maxLength,
    this.capitalization = TextCapitalization.none,
    this.onDone,
  });

  final String label;
  final String initial;
  final ValueChanged<String> onChanged;
  final String? hint;
  final String? helper;
  final String? error;
  final int? maxLength;
  final TextCapitalization capitalization;
  final VoidCallback? onDone;

  @override
  State<StepField> createState() => _StepFieldState();
}

class _StepFieldState extends State<StepField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String? below = widget.error ?? widget.helper;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: PbText.input.copyWith(fontSize: 18)),
        const SizedBox(height: 10),
        Semantics(
          label: widget.label,
          child: PbTextField(
            controller: _text,
            hint: widget.hint,
            maxLength: widget.maxLength,
            textCapitalization: widget.capitalization,
            textInputAction: TextInputAction.done,
            onChanged: widget.onChanged,
            onSubmitted: (_) => widget.onDone?.call(),
          ),
        ),
        if (below != null) ...[
          const SizedBox(height: 8),
          Text(
            below,
            style: widget.error != null ? PbText.message : PbText.bodySmall,
          ),
        ],
      ],
    );
  }
}
