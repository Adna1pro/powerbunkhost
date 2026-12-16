import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Makes anything feel tappable: it shrinks a little while pressed and
/// gives a light tick on tap. Cheap: only an AnimatedScale rebuilds.
class PbPressable extends StatefulWidget {
  const PbPressable({
    super.key,
    required this.onTap,
    required this.child,
    this.scale = 0.96,
    this.haptic = true,
  });

  final VoidCallback? onTap;
  final Widget child;

  /// Size while pressed (1 = no shrink).
  final double scale;
  final bool haptic;

  @override
  State<PbPressable> createState() => _PbPressableState();
}

class _PbPressableState extends State<PbPressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final bool on = widget.onTap != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: on ? (_) => _set(true) : null,
      onTapUp: on ? (_) => _set(false) : null,
      onTapCancel: on ? () => _set(false) : null,
      onTap: on
          ? () {
              if (widget.haptic) HapticFeedback.selectionClick();
              widget.onTap!();
            }
          : null,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
