import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/charge/charge_widgets.dart';
import 'package:powerbunkhost/widgets/pb_motion.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// The drawer over the map. It has two positions and nothing between:
///  - closed: a bar at the bottom ([peek]) and the start of the list
///    ([preview]), the map is free;
///  - open: full screen, with the list under the search bar.
///
/// Pull or tap the bar to open it. To close it, pull down from the top of
/// the list, pull the handle, or tap "Map".
class ChargeDrawer extends StatefulWidget {
  const ChargeDrawer({
    super.key,
    required this.controller,
    required this.extent,
    required this.barBottom,
    required this.peek,
    required this.builder,
    this.onExtent,
    this.showMapButton = true,
    this.extra = 0,
    this.preview,
    this.openLabel = 'Show the charger list',
  });

  final DraggableScrollableController controller;

  /// How much of the screen the drawer covers right now, 0 to 1.
  final ValueNotifier<double> extent;

  /// Bottom of the search bar (or trip panel), which stays on top of the
  /// open drawer. The list starts below it.
  final double barBottom;

  final Widget peek;
  final Widget Function(ScrollController controller) builder;

  /// Called on every move with the old and the new extent.
  final void Function(double from, double to)? onExtent;
  final bool showMapButton;

  /// More room in the closed drawer, for the route cards or [preview].
  final double extra;

  /// The start of the list under [peek], [extra] high. It runs on to the
  /// bottom edge of the screen, so it looks cut off: there is more.
  final Widget? preview;

  /// What a screen reader says for opening the drawer.
  final String openLabel;

  static const double _handle = 24;

  /// Height of the closed drawer. It grows with the phone's text size.
  static double closedHeight(BuildContext context, [double extra = 0]) =>
      _handle +
      extra +
      MediaQuery.textScalerOf(context).scale(56).clamp(56.0, 100.0) +
      MediaQuery.paddingOf(context).bottom;

  /// [closedHeight] as a part of a map that is [height] high.
  static double closedSize(
    BuildContext context,
    double height, [
    double extra = 0,
  ]) => height <= 0
      ? 0.1
      : (closedHeight(context, extra) / height).clamp(0.02, 0.6).toDouble();

  @override
  State<ChargeDrawer> createState() => _ChargeDrawerState();
}

class _ChargeDrawerState extends State<ChargeDrawer> {
  double _min = 0;
  double _height = 0;
  double _extra = 0; // [ChargeDrawer.extra], on its way to a new value

  bool get _isOpen => widget.extent.value > 0.5;

  void _go(bool open) {
    if (!widget.controller.isAttached) return;
    widget.controller.animateTo(
      open ? 1 : _min,
      duration: pbReduceMotion(context)
          ? const Duration(milliseconds: 1)
          : PbMotion.sheet,
      curve: PbMotion.curve,
    );
  }

  void _dragUpdate(DragUpdateDetails d) {
    if (!widget.controller.isAttached || _height <= 0) return;
    widget.controller.jumpTo(
      (widget.controller.size - d.delta.dy / _height).clamp(_min, 1.0),
    );
  }

  void _dragEnd(DragEndDetails d) {
    final double v = d.velocity.pixelsPerSecond.dy;
    _go(v.abs() > 300 ? v < 0 : widget.controller.size > (1 + _min) / 2);
  }

  /// The map changed height (keyboard, rotation, text size): a closed
  /// drawer stays exactly at its closed height.
  void _measure(double height) {
    final double min = ChargeDrawer.closedSize(context, height, _extra);
    final bool wasClosed = (widget.extent.value - _min).abs() < 0.01;
    final bool changed = _min == 0 || (min - _min).abs() > 0.0005;
    _height = height;
    _min = min;
    if (!changed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!widget.controller.isAttached) return;
      if (wasClosed) widget.controller.jumpTo(_min);
      widget.extent.value = widget.controller.size;
    });
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween<double>(end: widget.extra),
    // While the drawer is open nobody sees the closed height change, so it
    // changes at once: on its way down the drawer then stops at the new one.
    duration: pbReduceMotion(context) || widget.extent.value - _min > 0.01
        ? Duration.zero
        : PbMotion.sheet,
    curve: PbMotion.curve,
    builder: (context, extra, _) {
      _extra = extra;
      return _layout();
    },
  );

  Widget _layout() => LayoutBuilder(
    builder: (context, box) {
      _measure(box.maxHeight);
      return Stack(
        children: [
          Positioned.fill(
            child: NotificationListener<DraggableScrollableNotification>(
              onNotification: (n) {
                final double from = widget.extent.value;
                widget.extent.value = n.extent;
                widget.onExtent?.call(from, n.extent);
                return false;
              },
              child: DraggableScrollableSheet(
                controller: widget.controller,
                initialChildSize: _min,
                minChildSize: _min,
                maxChildSize: 1,
                snap: true,
                builder: (context, sc) => _panel(widget.builder(sc)),
              ),
            ),
          ),
          if (widget.showMapButton)
            Positioned(
              left: 0,
              right: 0,
              bottom: 20 + MediaQuery.paddingOf(context).bottom,
              child: ValueListenableBuilder<double>(
                valueListenable: widget.extent,
                builder: (context, e, child) => IgnorePointer(
                  ignoring: e < 0.9,
                  child: AnimatedOpacity(
                    opacity: e < 0.9 ? 0 : 1,
                    duration: PbMotion.quick,
                    child: child,
                  ),
                ),
                child: Center(child: _MapButton(onTap: () => _go(false))),
              ),
            ),
        ],
      );
    },
  );

  Widget _panel(Widget list) => ListenableBuilder(
    listenable: widget.extent,
    child: list,
    builder: (context, child) {
      final double e = widget.extent.value.clamp(_min, 1.0);
      final double t = ((e - _min) / (1 - _min)).clamp(0.0, 1.0);
      // While the drawer slides behind the search bar, its content waits
      // below the bar.
      final double gap = math.max(0, widget.barBottom + 6 - (1 - e) * _height);
      final double corner = PbRadii.sheetTop * ((1 - t) / 0.15).clamp(0.0, 1.0);
      return DecoratedBox(
        decoration: BoxDecoration(
          color: PbColors.sheet,
          borderRadius: BorderRadius.vertical(top: Radius.circular(corner)),
          boxShadow: PbColors.floatShadow,
        ),
        child: Padding(
          padding: EdgeInsets.only(top: gap),
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned.fill(
                top: ChargeDrawer._handle,
                child: IgnorePointer(
                  ignoring: t < 0.5,
                  child: Opacity(
                    opacity: ((t - 0.1) / 0.3).clamp(0.0, 1.0),
                    child: child,
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                // Closed: the whole bar opens the drawer. Open: the handle.
                height: t < 0.5
                    ? ChargeDrawer.closedHeight(context, _extra)
                    : ChargeDrawer._handle + 4,
                child: Semantics(
                  button: true,
                  label: _isOpen ? 'Show the map' : widget.openLabel,
                  onTap: () => _go(!_isOpen),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: () => _go(!_isOpen),
                    onVerticalDragUpdate: _dragUpdate,
                    onVerticalDragEnd: _dragEnd,
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        const Positioned(
                          left: 0,
                          right: 0,
                          top: 10,
                          child: ChargeSheetHandle(),
                        ),
                        if (t < 0.3)
                          Positioned(
                            left: 24,
                            right: 24,
                            top: ChargeDrawer._handle - 2,
                            // Its final size, also while the drawer is still growing
                            // or shrinking to it.
                            height:
                                ChargeDrawer.closedHeight(
                                  context,
                                  widget.preview == null ? widget.extra : 0,
                                ) -
                                MediaQuery.paddingOf(context).bottom -
                                ChargeDrawer._handle -
                                4,
                            child: Opacity(
                              opacity: (1 - t / 0.2).clamp(0.0, 1.0),
                              child: widget.peek,
                            ),
                          ),
                        if (t < 0.3 && widget.preview != null)
                          Positioned(
                            left: 20,
                            right: 20,
                            top:
                                ChargeDrawer.closedHeight(context) -
                                MediaQuery.paddingOf(context).bottom,
                            bottom: 0,
                            child: Opacity(
                              opacity: (1 - t / 0.2).clamp(0.0, 1.0),
                              child: widget.preview,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Floating "Map" button over the open list.
class _MapButton extends StatelessWidget {
  const _MapButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: PbPressable(
      onTap: onTap,
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: PbColors.brand,
          borderRadius: BorderRadius.circular(PbRadii.button),
          boxShadow: PbColors.floatShadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.map300, size: 18, color: PbColors.onBrand),
            const SizedBox(width: 8),
            Text(
              'Map',
              style: PbText.chip.copyWith(
                fontSize: 14.5,
                color: PbColors.onBrand,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
