import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Makes anything feel tappable: it shrinks a little while pressed and
/// gives a light tick on tap. Cheap: only an AnimatedScale rebuilds.
///
/// Use [PbPressable.builder] when the child should also change its look
/// while it is touched (see ChargeRowCard).
class PbPressable extends StatefulWidget {
  const PbPressable({
    super.key,
    required this.onTap,
    required Widget this.child,
    this.scale = 0.96,
    this.haptic = true,
  }) : builder = null;

  const PbPressable.builder({
    super.key,
    required this.onTap,
    required Widget Function(BuildContext context, bool pressed) this.builder,
    this.scale = 1,
    this.haptic = true,
  }) : child = null;

  final VoidCallback? onTap;
  final Widget? child;

  /// Draws the child; `pressed` is true while a finger is on it, or while a
  /// mouse hovers over it (phones have no hover).
  final Widget Function(BuildContext context, bool pressed)? builder;

  /// Size while pressed (1 = no shrink).
  final double scale;
  final bool haptic;

  /// How long a press stays visible at least. In a scrolling list Flutter
  /// reports a quick tap's "down" and "up" at the same moment, so without
  /// this the feedback would never be seen.
  static const Duration minHold = Duration(milliseconds: 130);

  @override
  State<PbPressable> createState() => _PbPressableState();
}

class _PbPressableState extends State<PbPressable> {
  bool _down = false;
  bool _hover = false;
  Timer? _release;
  final Stopwatch _held = Stopwatch();

  void _press() {
    _release?.cancel();
    _held
      ..reset()
      ..start();
    if (!_down) setState(() => _down = true);
  }

  void _lift() {
    if (!_down) return;
    final Duration left = PbPressable.minHold - _held.elapsed;
    _release?.cancel();
    if (left <= Duration.zero) {
      setState(() => _down = false);
      return;
    }
    _release = Timer(left, () {
      if (mounted) setState(() => _down = false);
    });
  }

  @override
  void dispose() {
    _release?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool on = widget.onTap != null;
    final Widget child =
        widget.child ?? widget.builder!(context, on && (_down || _hover));
    final Widget detector = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: on ? (_) => _press() : null,
      onTapUp: on ? (_) => _lift() : null,
      onTapCancel: on ? _lift : null,
      onTap: on
          ? () {
              if (widget.haptic) HapticFeedback.selectionClick();
              widget.onTap!();
            }
          : null,
      child: widget.scale == 1
          ? child
          : AnimatedScale(
              scale: _down ? widget.scale : 1,
              duration: const Duration(milliseconds: 110),
              curve: Curves.easeOut,
              child: child,
            ),
    );
    if (!on) return detector;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: widget.builder == null
          ? null
          : (_) => setState(() => _hover = true),
      onExit: widget.builder == null
          ? null
          : (_) => setState(() => _hover = false),
      child: detector,
    );
  }
}
