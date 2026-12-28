import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';

/// Address card under the map: tag, title, subtitle and the "Use this location" button.
/// While [loading] it shows a shimmer skeleton.
/// While [needsSearch] it shows "Search your address", an optional action
/// button, and a disabled "Use this location".
class LocationCard extends StatelessWidget {
  const LocationCard({
    super.key,
    required this.loading,
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onUse,
    this.needsSearch = false,
    this.message = '',
    this.actionLabel,
    this.onAction,
  });

  final bool loading;

  /// "Detected location", "Pin adjusted", "Searched address"
  final String tag;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onUse;

  /// Location is off and no address has been searched yet.
  final bool needsSearch;

  /// Why location is off (shown in the empty state).
  final String message;

  /// Button next to the message, e.g. "Turn on location". null = no button.
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: PbColors.line, spreadRadius: 1)],
      ),
      child: AnimatedSize(
        duration: PbMotion.card,
        curve: PbMotion.curve,
        alignment: Alignment.topCenter,
        child: AnimatedSwitcher(
          duration: PbMotion.card,
          child: loading
              ? const _Skeleton(key: ValueKey('skel'))
              : needsSearch
              ? _NeedsSearch(
            key: const ValueKey('needs'),
            message: message,
            actionLabel: actionLabel,
            onAction: onAction,
          )
              : _Content(
            key: const ValueKey('content'),
            tag: tag,
            title: title,
            subtitle: subtitle,
            selected: selected,
            onUse: onUse,
          ),
        ),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({
    super.key,
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onUse,
  });

  final String tag;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onUse;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: PbColors.orangeTint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(LucideIcons.mapPin,
                  size: 20, color: PbColors.indigo),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tag,
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: PbColors.blue,
                    ),
                  ),
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                      color: PbColors.indigo,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: PbText.bodySmall.copyWith(fontSize: 13.5),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _UseButton(selected: selected, onTap: onUse),
      ],
    );
  }
}

/// Empty state: location is off, so the user must search an address.
class _NeedsSearch extends StatelessWidget {
  const _NeedsSearch({
    super.key,
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: PbColors.orangeTint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(LucideIcons.search,
                  size: 20, color: PbColors.indigo),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Search your address',
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                      color: PbColors.indigo,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    message,
                    style: PbText.bodySmall.copyWith(fontSize: 13.5),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (actionLabel != null && onAction != null) ...[
          const SizedBox(height: 14),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onAction,
            child: Container(
              height: 46,
              width: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: PbColors.brand,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                actionLabel!,
                style: TextStyle(
                  fontFamily: PbText.family,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: PbColors.onBrand,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        const _UseButton(selected: false, onTap: null),
      ],
    );
  }
}

class _UseButton extends StatelessWidget {
  const _UseButton({required this.selected, required this.onTap});

  final bool selected;

  /// null = disabled (greyed out).
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    final Color accent = enabled ? PbColors.blue : PbColors.ink.withAlpha(0x33);
    final Color fg = selected
        ? PbColors.onBrand
        : (enabled ? PbColors.blue : PbColors.ink.withAlpha(0x66));

    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: PbMotion.card,
          height: 46,
          width: double.infinity,
          decoration: BoxDecoration(
            color: selected ? PbColors.blue : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: accent, width: 1.5),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                Icon(LucideIcons.check, size: 18, color: fg),
                const SizedBox(width: 7),
              ],
              AnimatedDefaultTextStyle(
                duration: PbMotion.card,
                style: TextStyle(
                  fontFamily: PbText.family,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
                child: Text(selected ? 'Location selected' : 'Use this location'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shimmer placeholder (42px bar) shown while the location is detected.
class _Skeleton extends StatefulWidget {
  const _Skeleton({super.key});

  @override
  State<_Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<_Skeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Container(
        height: 42,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: LinearGradient(
            colors: [
              PbColors.line,
              PbColors.backdrop,
              PbColors.line,
            ],
            tileMode: TileMode.repeated,
            transform: _SlideGradient(_c.value),
          ),
        ),
      ),
    );
  }
}

class _SlideGradient extends GradientTransform {
  const _SlideGradient(this.t);

  final double t;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(bounds.width * t, 0, 0);
  }
}