import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/body_type.dart';

export 'package:powerbunkhost/models/body_type.dart';

/// A small side-view line drawing (Lucide-like stroke) of a vehicle body.
class VehicleGlyph extends StatelessWidget {
  const VehicleGlyph({
    super.key,
    required this.body,
    this.size = 28,
    this.color,
  });

  final BodyType body;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: body.name,
      child: CustomPaint(
        size: Size.square(size),
        painter: _GlyphPainter(body, color ?? PbColors.ink),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.body, this.color);

  final BodyType body;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final Paint p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    void wheel(double x, double y, double r) =>
        canvas.drawCircle(Offset(x, y), r, p);

    void line(List<double> xy) {
      final Path path = Path()..moveTo(xy[0], xy[1]);
      for (int i = 2; i < xy.length; i += 2) {
        path.lineTo(xy[i], xy[i + 1]);
      }
      canvas.drawPath(path, p);
    }

    // A four-wheeler: [top] is the outline from the back bottom (2.5, 16.5)
    // to the front bottom (21.5, 16.5); the sill runs between the wheels.
    void car(Path top, {double back = 7, double front = 17}) {
      canvas.drawPath(top, p);
      line([2.5, 16.5, back - 2.4, 16.5]);
      line([back + 2.4, 16.5, front - 2.4, 16.5]);
      line([front + 2.4, 16.5, 21.5, 16.5]);
      wheel(back, 16.5, 2.1);
      wheel(front, 16.5, 2.1);
    }

    switch (body) {
      case BodyType.hatchback:
        car(
          Path()
            ..moveTo(2.5, 16.5)
            ..lineTo(2.5, 11)
            ..quadraticBezierTo(2.6, 8, 5, 7.6)
            ..lineTo(12.8, 7.6)
            ..lineTo(16.4, 11)
            ..lineTo(20.4, 11.7)
            ..quadraticBezierTo(21.5, 12, 21.5, 13.2)
            ..lineTo(21.5, 16.5),
        );
        line([10, 7.8, 10, 11]);
      case BodyType.sedan:
        car(
          Path()
            ..moveTo(2.5, 16.5)
            ..lineTo(2.5, 12.2)
            ..lineTo(5.6, 11.4)
            ..lineTo(8.2, 8.2)
            ..lineTo(14, 8.2)
            ..lineTo(17, 11.2)
            ..lineTo(20.6, 11.8)
            ..quadraticBezierTo(21.5, 12, 21.5, 13.2)
            ..lineTo(21.5, 16.5),
        );
        line([11.2, 8.4, 11.2, 11.2]);
      case BodyType.suv:
        car(
          Path()
            ..moveTo(2.5, 16.5)
            ..lineTo(2.5, 9)
            ..quadraticBezierTo(2.5, 6.4, 5, 6.4)
            ..lineTo(14.6, 6.4)
            ..lineTo(17.6, 10.2)
            ..lineTo(20.7, 10.8)
            ..quadraticBezierTo(21.5, 11, 21.5, 12.2)
            ..lineTo(21.5, 16.5),
        );
        line([2.5, 10.2, 17.6, 10.2]);
        line([10.5, 6.6, 10.5, 10.2]);
      case BodyType.mpv:
        car(
          Path()
            ..moveTo(2.5, 16.5)
            ..lineTo(2.5, 8)
            ..quadraticBezierTo(2.5, 5.8, 4.8, 5.8)
            ..lineTo(15.2, 5.8)
            ..lineTo(19.6, 10.4)
            ..quadraticBezierTo(21.5, 10.9, 21.5, 12.4)
            ..lineTo(21.5, 16.5),
          back: 6.6,
        );
        line([2.5, 10.4, 19.6, 10.4]);
        line([8.4, 6, 8.4, 10.4]);
        line([13, 6, 13, 10.4]);
      case BodyType.coupe:
        car(
          Path()
            ..moveTo(2.5, 16.5)
            ..lineTo(2.5, 13.2)
            ..quadraticBezierTo(3, 11.8, 5.2, 11.3)
            ..lineTo(8.6, 9.2)
            ..quadraticBezierTo(10, 8.5, 12, 8.5)
            ..lineTo(13.6, 8.5)
            ..lineTo(17.2, 11.3)
            ..lineTo(20.8, 12.2)
            ..quadraticBezierTo(21.5, 12.5, 21.5, 13.6)
            ..lineTo(21.5, 16.5),
        );
      case BodyType.pickup:
        car(
          Path()
            ..moveTo(2.5, 16.5)
            ..lineTo(2.5, 11)
            ..lineTo(11, 11)
            ..lineTo(11, 7)
            ..lineTo(15.6, 7)
            ..lineTo(18, 10.6)
            ..lineTo(20.8, 11.1)
            ..quadraticBezierTo(21.5, 11.3, 21.5, 12.4)
            ..lineTo(21.5, 16.5),
        );
      case BodyType.van:
        car(
          Path()
            ..moveTo(2.5, 16.5)
            ..lineTo(2.5, 7)
            ..quadraticBezierTo(2.5, 6, 3.5, 6)
            ..lineTo(15.8, 6)
            ..quadraticBezierTo(16.8, 6, 17.4, 6.8)
            ..lineTo(20.8, 11)
            ..quadraticBezierTo(21.5, 11.6, 21.5, 12.6)
            ..lineTo(21.5, 16.5),
          back: 6.6,
        );
        line([14, 6.2, 14, 10.8, 19.5, 10.8]);
      case BodyType.truck:
        canvas.drawRRect(
          RRect.fromLTRBR(2, 5, 14, 14.6, const Radius.circular(1)),
          p,
        );
        line([14, 14.6, 14, 8, 18, 8, 21.6, 11.6, 21.6, 14.6, 20.2, 14.6]);
        line([8.2, 14.6, 15.8, 14.6]);
        line([2, 14.6, 3.8, 14.6]);
        wheel(6, 15.6, 2);
        wheel(18, 15.6, 2);
      case BodyType.bus:
        canvas.drawRRect(
          RRect.fromLTRBR(2, 5.5, 22, 15, const Radius.circular(1.8)),
          p,
        );
        line([2, 10, 22, 10]);
        line([7, 5.7, 7, 10]);
        line([12, 5.7, 12, 10]);
        line([17, 5.7, 17, 10]);
        wheel(6.5, 16.2, 1.9);
        wheel(17.5, 16.2, 1.9);
      case BodyType.scooter:
        wheel(5.2, 16.6, 2.6);
        wheel(18.8, 16.6, 2.6);
        // Seat and rear body, floorboard, front apron and handlebar.
        line([3, 12.4, 4.2, 10.4, 11.4, 10.4, 12, 11.6, 12, 14.6, 15.4, 14.6]);
        line([15.4, 14.6, 17.6, 8, 16.6, 5, 15, 5]);
        line([16.6, 5, 19, 5]);
        line([17.6, 8, 18.8, 16.6]);
      case BodyType.motorcycle:
        wheel(5, 16, 3);
        wheel(19, 16, 3);
        line([5, 16, 9.4, 11.2, 14.4, 11.2, 19, 16]);
        line([7, 9.6, 10.4, 9.6]);
        line([10.8, 9.2, 13.4, 8, 15.6, 8.6]);
        line([19, 16, 16.8, 7.6, 18.6, 6.4]);
      case BodyType.auto:
        // Canopy, open side, nose.
        line([3, 14.2, 3, 8.4]);
        final Path c = Path()
          ..moveTo(3, 8.4)
          ..quadraticBezierTo(3, 5.6, 6.2, 5.6)
          ..lineTo(15, 5.6)
          ..quadraticBezierTo(16.6, 5.6, 17.2, 7.2)
          ..lineTo(19.6, 13)
          ..lineTo(21.2, 14.6)
          ..lineTo(21.2, 16);
        canvas.drawPath(c, p);
        line([8.4, 5.8, 8.4, 11.6, 13.6, 11.6]);
        line([3, 14.2, 4.6, 14.2]);
        line([9.4, 14.2, 16.6, 14.2]);
        wheel(7, 15.2, 2.2);
        wheel(19, 16, 1.9);
      case BodyType.erickshaw:
        line([2.6, 6, 18.4, 6]);
        line([3.8, 6, 3.8, 13.6]);
        line([16.6, 6, 16.6, 11.6, 19.6, 8.6]);
        line([3.8, 10.8, 11, 10.8, 11, 13.6]);
        line([2.6, 13.6, 4.2, 13.6]);
        line([8.8, 13.6, 16, 13.6, 19.8, 13.6]);
        wheel(6.5, 15.4, 2.2);
        wheel(18.4, 16, 1.9);
      case BodyType.cargo3w:
        line([2.5, 14.2, 2.5, 9.6, 11.2, 9.6, 11.2, 14.2]);
        final Path cab = Path()
          ..moveTo(11.2, 14.2)
          ..lineTo(11.2, 7)
          ..quadraticBezierTo(11.2, 5.6, 12.6, 5.6)
          ..lineTo(16, 5.6)
          ..quadraticBezierTo(17.1, 5.6, 17.6, 6.6)
          ..lineTo(20.2, 12.8)
          ..lineTo(21.2, 14.2);
        canvas.drawPath(cab, p);
        line([2.5, 14.2, 4.2, 14.2]);
        line([8.8, 14.2, 16.6, 14.2]);
        wheel(6.5, 15.4, 2.2);
        wheel(19, 16, 1.9);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.body != body || old.color != color;
}
