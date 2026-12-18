import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';

/// Stylised Chennai-style map, ported from the HTML SVG (viewBox 361 x 262).
/// Scales to cover the available box (like preserveAspectRatio="slice").
class MapPainter extends CustomPainter {
  const MapPainter();

  static const double vbW = 361;
  static const double vbH = 262;

  @override
  void paint(Canvas canvas, Size size) {
    final double scale =
    (size.width / vbW) > (size.height / vbH) ? size.width / vbW : size.height / vbH;
    final double dx = (size.width - vbW * scale) / 2;
    final double dy = (size.height - vbH * scale) / 2;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(dx, dy);
    canvas.scale(scale);

    // Land
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, vbW, vbH),
      Paint()..color = PbColors.backdrop,
    );

    // Sea strip (blue at 13%)
    final sea = Path()
      ..moveTo(262, 0)
      ..lineTo(361, 0)
      ..lineTo(361, 262)
      ..lineTo(282, 262)
      ..quadraticBezierTo(252, 142, 262, 0)
      ..close();
    canvas.drawPath(sea, Paint()..color = const Color(0x00000000));

    // City blocks (ink at 6%)
    const blocks = <List<double>>[
      [14, 14, 70, 56],
      [96, 14, 60, 56],
      [14, 96, 70, 52],
      [96, 100, 60, 48],
      [180, 14, 64, 66],
      [180, 104, 70, 50],
      [14, 176, 90, 70],
      [120, 176, 70, 70],
      [210, 184, 60, 60],
    ];
    final blockPaint = Paint()..color = PbColors.ink.withAlpha(0x0F);
    for (final b in blocks) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(b[0], b[1], b[2], b[3]),
          const Radius.circular(8),
        ),
        blockPaint,
      );
    }

    // Roads (white, round caps)
    final road12 = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 12;

    final roads = Path()
      ..moveTo(0, 84)
      ..lineTo(300, 84)
      ..moveTo(0, 162)
      ..lineTo(290, 162)
      ..moveTo(0, 252)
      ..lineTo(280, 252)
      ..moveTo(88, 0)
      ..lineTo(88, 262)
      ..moveTo(168, 0)
      ..lineTo(168, 262)
      ..moveTo(252, 0)
      ..quadraticBezierTo(232, 120, 272, 262);
    canvas.drawPath(roads, road12);

    final diagonal = Path()
      ..moveTo(0, 40)
      ..lineTo(260, 230);
    canvas.drawPath(diagonal, road12..strokeWidth = 7);

    // Dashed yellow coastline: dash 2, gap 9, round caps, width 5
    final coast = Path()
      ..moveTo(262, 0)
      ..quadraticBezierTo(248, 120, 282, 262);
    final coastPaint = Paint()
      ..color = PbColors.yellow
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5;
    for (final PathMetric m in coast.computeMetrics()) {
      double d = 0;
      while (d < m.length) {
        final double end = (d + 2).clamp(0, m.length).toDouble();
        canvas.drawPath(m.extractPath(d, end), coastPaint);
        d += 11; // 2 dash + 9 gap
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant MapPainter oldDelegate) => true;
}
