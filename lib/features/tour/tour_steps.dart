import 'package:flutter/widgets.dart';

/// One tip: what it says, and the real button it points at.
class TourStep {
  const TourStep({
    required this.title,
    required this.body,
    required this.target,
    this.radius,
    this.pad = 6,
    this.prepare,
    this.leave,
    this.onTarget,
  });

  final String title;
  final String body;

  /// Where the button is on the screen right now. It is asked again on every
  /// frame, so the highlight follows a button that moves.
  final Rect? Function() target;

  /// Corners of the button. null = a pill or circle.
  final double? radius;

  /// Free space between the button and the white ring.
  final double pad;

  /// Brings the button into view before the tip shows, e.g. scrolls to it.
  final Future<void> Function()? prepare;

  /// Puts things back when the tip is left.
  final VoidCallback? leave;

  /// The highlighted button itself was tapped. null = the same as Next.
  final VoidCallback? onTarget;
}

/// Where the widget with [key] is on the screen, or null if it isn't there.
Rect? rectOf(GlobalKey key) {
  final RenderObject? r = key.currentContext?.findRenderObject();
  if (r is! RenderBox || !r.attached || !r.hasSize) return null;
  return MatrixUtils.transformRect(
    r.getTransformTo(null),
    Offset.zero & r.size,
  );
}
