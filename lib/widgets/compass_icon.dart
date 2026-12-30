import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';

/// Compass for the map button: a ring with a red north needle.
/// It turns so that the red end always points to real north.
/// [locked] = north lock is on (ring turns purple).
class CompassIcon extends StatelessWidget {
  const CompassIcon({super.key, required this.bearing, required this.locked});

  final double bearing;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -bearing * math.pi / 180,
      child: CustomPaint(
        size: const Size(26, 26),
        painter: _CompassPainter(locked),
      ),
    );
  }
}

class _CompassPainter extends CustomPainter {
  const _CompassPainter(this.locked);

  final bool locked;

  @override
  void paint(Canvas canvas, Size s) {
    final Offset c = Offset(s.width / 2, s.height / 2);
    final double r = s.width / 2 - 1.5;

    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = locked ? 2.4 : 1.8
        ..color = locked ? PbColors.blue : PbColors.ink.withAlpha(0x8C),
    );

    // North tick on the ring.
    canvas.drawLine(
      Offset(c.dx, c.dy - r),
      Offset(c.dx, c.dy - r + 4),
      Paint()
        ..color = PbColors.error
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    final double n = r - 5;
    final Path north = Path()
      ..moveTo(c.dx, c.dy - n)
      ..lineTo(c.dx + 4, c.dy)
      ..lineTo(c.dx - 4, c.dy)
      ..close();
    final Path south = Path()
      ..moveTo(c.dx, c.dy + n)
      ..lineTo(c.dx + 4, c.dy)
      ..lineTo(c.dx - 4, c.dy)
      ..close();
    canvas.drawPath(south, Paint()..color = PbColors.ink.withAlpha(0x8C));
    canvas.drawPath(north, Paint()..color = PbColors.error);
    canvas.drawCircle(c, 1.6, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _CompassPainter old) => true; // colours follow the theme
}