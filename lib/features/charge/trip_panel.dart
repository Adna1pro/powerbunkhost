import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_motion.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// Google Maps–style From / To box that replaces the search bar once a
/// place is chosen. Every field is tappable (to change it), "+" on the left
/// adds a stop (up to 3), and every row can be dragged to another place, by
/// its handle or after a long press. With only a start and a destination,
/// ⇅ on the right swaps them in one tap.
class TripPanel extends StatelessWidget {
  const TripPanel({
    super.key,
    required this.from,
    required this.to,
    required this.stops,
    required this.onBack,
    required this.onEditFrom,
    required this.onEditTo,
    required this.onEditStop,
    required this.onRemoveStop,
    required this.onSwap,
    required this.onMove,
    this.onAddStop,
  });

  final String from;
  final String to;

  /// The stops in order, with the drive time to each once it is known.
  final List<({String name, String? time})> stops;
  final VoidCallback onBack;
  final VoidCallback onEditFrom;
  final VoidCallback onEditTo;
  final ValueChanged<int> onEditStop;
  final ValueChanged<int> onRemoveStop;
  final VoidCallback onSwap;

  /// A row was dragged from one place to another: 0 = start, then the
  /// stops, last = destination. The second number is its final place.
  final void Function(int from, int to) onMove;

  /// Null when 3 stops are already set.
  final VoidCallback? onAddStop;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 5, 4, 5),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2614101F),
            blurRadius: 20,
            offset: Offset(0, 8),
            spreadRadius: -4,
          ),
        ],
      ),
      child: SizedBox(
        height: _Field.rowHeight * (stops.length + 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Left: back beside "From", "+" (add stop) between the fields.
            SizedBox(
              width: 44,
              child: Column(
                children: [
                  SizedBox(
                    height: _Field.rowHeight,
                    child: Center(
                      child: _Round(
                        icon: LucideIcons.arrowLeft300,
                        label: 'Back',
                        onTap: onBack,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: _Round(
                        icon: LucideIcons.plus300,
                        label: 'Add stop',
                        onTap: onAddStop,
                        outlined: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ReorderableListView.builder(
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: stops.length + 2,
                itemBuilder: (context, i) =>
                    ReorderableDelayedDragStartListener(
                      key: ValueKey<int>(i),
                      index: i,
                      child: _row(i),
                    ),
                proxyDecorator: (child, i, animation) =>
                    _Lifted(animation: animation, child: child),
                onReorderStart: (_) => HapticFeedback.mediumImpact(),
                onReorderItem: (from, to) {
                  if (from != to) onMove(from, to);
                },
              ),
            ),
            if (stops.isEmpty)
              SizedBox(
                width: 44,
                child: Center(
                  child: _Round(
                    icon: LucideIcons.arrowUpDown300,
                    label: 'Swap start and destination',
                    onTap: onSwap,
                  ),
                ),
              )
            else
              const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }

  Widget _row(int i) {
    if (i == 0) {
      return _Field(
        index: i,
        marker: const _Dot(hollow: true),
        text: from,
        muted: from == 'Your location',
        onTap: onEditFrom,
      );
    }
    if (i == stops.length + 1) {
      return _Field(
        index: i,
        marker: Icon(LucideIcons.mapPin300, size: 16, color: PbColors.ink),
        text: to,
        muted: to == 'Your location',
        onTap: onEditTo,
      );
    }
    return _Field(
      index: i,
      marker: _Num(i),
      text: stops[i - 1].name,
      time: stops[i - 1].time,
      onTap: () => onEditStop(i - 1),
      onRemove: () => onRemoveStop(i - 1),
    );
  }
}

/// The row under the finger: it lifts off the panel a little.
class _Lifted extends StatelessWidget {
  const _Lifted({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        final double t = Curves.easeOut.transform(animation.value);
        return Transform.scale(
          scale: pbReduceMotion(context) ? 1 : 1 + 0.03 * t,
          child: Stack(
            children: [
              Positioned.fill(
                top: _Field.gap,
                bottom: _Field.gap,
                child: Opacity(
                  opacity: t,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: PbColors.floatShadow,
                    ),
                  ),
                ),
              ),
              child!,
            ],
          ),
        );
      },
    ),
  );
}

class _Field extends StatelessWidget {
  const _Field({
    required this.index,
    required this.marker,
    required this.text,
    required this.onTap,
    this.onRemove,
    this.time,
    this.muted = false,
  });

  /// Space above and below each field.
  static const double gap = 3;
  static const double rowHeight = 42 + 2 * gap;

  final int index;
  final Widget marker;
  final String text;
  final VoidCallback onTap;
  final VoidCallback? onRemove;
  final String? time;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: gap),
      child: Semantics(
        button: true,
        label: 'Change $text',
        child: PbPressable(
          onTap: onTap,
          child: Container(
            height: 42,
            padding: const EdgeInsets.only(left: 12),
            decoration: BoxDecoration(
              color: PbColors.backdrop,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                SizedBox(width: 18, child: Center(child: marker)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: muted ? PbColors.muted : PbColors.ink,
                    ),
                  ),
                ),
                if (time != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text(
                      time!,
                      style: PbText.bodySmall.copyWith(fontSize: 13),
                    ),
                  ),
                if (onRemove != null)
                  PbPressable(
                    onTap: onRemove,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 13, 6, 13),
                      child: Icon(
                        LucideIcons.x300,
                        size: 16,
                        color: PbColors.muted,
                      ),
                    ),
                  ),
                Semantics(
                  label: 'Drag to reorder',
                  child: ReorderableDragStartListener(
                    index: index,
                    child: Container(
                      width: 40,
                      height: 42,
                      color: Colors.transparent,
                      child: Icon(
                        LucideIcons.equal300,
                        size: 18,
                        color: PbColors.muted,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Round extends StatelessWidget {
  const _Round({
    required this.icon,
    required this.label,
    required this.onTap,
    this.outlined = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final bool off = onTap == null;
    return Semantics(
      button: true,
      label: label,
      child: PbPressable(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: outlined
              ? BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: off ? PbColors.line : PbColors.ink,
                    width: 1.5,
                  ),
                )
              : null,
          child: Icon(
            icon,
            size: outlined ? 16 : 20,
            color: off ? PbColors.line : PbColors.ink,
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({this.hollow = false});

  final bool hollow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: hollow ? PbColors.white : PbColors.brand,
        border: Border.all(color: PbColors.brand, width: 1),
      ),
    );
  }
}

class _Num extends StatelessWidget {
  const _Num(this.n);

  final int n;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 16,
      height: 16,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: PbColors.brand, shape: BoxShape.circle),
      child: Text(
        '$n',
        style: TextStyle(
          fontFamily: PbText.family,
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: PbColors.onBrand,
        ),
      ),
    );
  }
}
