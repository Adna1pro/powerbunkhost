// lib/widgets/station_pin.dart
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/charge/map_clustering.dart';

/// Icons for the station layer, drawn in code (no image files needed).
/// Drawn at 3x so they stay sharp on high-density screens.
const double _scale = 3;

/// Pins stay brown with mint in both themes: with their white ring they read
/// on light, dark and satellite maps alike.
const Color _pinFill = PbColors.espresso;
const Color _onPin = PbColors.mint;

Future<BitmapDescriptor> _toIcon(
    ui.PictureRecorder rec, double w, double h) async {
  final ui.Image img = await rec
      .endRecording()
      .toImage((w * _scale).round(), (h * _scale).round());
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  return BitmapDescriptor.bytes(
    data!.buffer.asUint8List(),
    imagePixelRatio: _scale,
  );
}

/// The charger pin: a brown map pin with a white ring (so it reads on
/// light, dark and satellite maps), a bolt, and a shadow on the ground.
/// [selected] is mint and a third bigger; [free] adds a green dot (a port is
/// free now); [busy] fades it (all ports in use); [stop] puts the trip stop
/// number in place of the bolt.
Future<BitmapDescriptor> buildStationPinIcon({
  bool selected = false,
  bool free = false,
  bool busy = false,
  int? stop,
}) async {
  final double k = selected ? 1.5 : 1.12;
  final Color fill = selected
      ? PbColors.mint
      : (busy ? const Color(0xFF94867B) : _pinFill);
  final Color mark = selected
      ? PbColors.espresso
      : (busy ? Colors.white : _onPin);
  final double w = 40 * k, h = 52 * k;
  final ui.PictureRecorder rec = ui.PictureRecorder();
  final Canvas c = Canvas(rec)
    ..scale(_scale)
    ..scale(k);

  // The classic map pin (as in Google Maps): a round head whose sides run
  // straight down, as tangents, to a sharp point at the bottom. The marker's
  // anchor is the bottom centre, so the point sits on the charger.
  const Offset mid = Offset(20, 18);
  const double r = 15;
  const Offset tip = Offset(20, 49);
  final double d = tip.dy - mid.dy;
  final double a = math.acos(r / d); // angle from "down" to each tangent
  final Path pin = Path()
    ..moveTo(tip.dx, tip.dy)
    ..lineTo(mid.dx + r * math.sin(a), mid.dy + r * math.cos(a))
    ..arcTo(
      Rect.fromCircle(center: mid, radius: r),
      math.pi / 2 - a,
      -(2 * math.pi - 2 * a),
      false,
    )
    ..close();

  // Where the pin touches the ground.
  c.drawOval(
    Rect.fromCenter(center: tip, width: 15, height: 5),
    Paint()
      ..color = const Color(0x59140C06)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6),
  );
  c.drawShadow(pin, const Color(0xFF000000), 3, true);
  c.drawPath(
    pin,
    Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeJoin = StrokeJoin.round,
  );
  c.drawPath(pin, Paint()..color = fill);
  if (selected) {
    // Mint on a light map needs a brown outline inside the white ring.
    c.drawPath(
      pin,
      Paint()
        ..color = PbColors.espresso
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  if (stop != null) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: '$stop',
        style: TextStyle(
          fontFamily: PbText.family,
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: mark,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, mid - Offset(tp.width / 2, tp.height / 2));
  } else {
    // Lightning bolt, centred in the head.
    final Path bolt = Path()
      ..moveTo(21.6, 9.5)
      ..lineTo(13.4, 21)
      ..lineTo(19, 21)
      ..lineTo(17.8, 28.5)
      ..lineTo(26.4, 16.6)
      ..lineTo(20.6, 16.6)
      ..close();
    c.drawPath(bolt.shift(const Offset(0, -1)), Paint()..color = mark);
  }
  if (free) {
    const Offset dot = Offset(32, 7.5);
    // A deeper mint than the brand one, so it shows on a light map.
    c.drawCircle(dot, 6.4, Paint()..color = Colors.white);
    c.drawCircle(dot, 4.6, Paint()..color = const Color(0xFF2FA37F));
  }
  return _toIcon(rec, w, h);
}

/// Brown circle with a mint number: [count] stations close together.
Future<BitmapDescriptor> buildClusterIcon(int count) async {
  // The bubble grows a little with the number, so the full count fits.
  final double r = clusterBubbleRadius(count);
  final double s = 2 * r + 4; // room for the soft shadow
  final ui.PictureRecorder rec = ui.PictureRecorder();
  final Canvas c = Canvas(rec)..scale(_scale);
  final Offset mid = Offset(s / 2, s / 2);

  c.drawCircle(
    mid + const Offset(0, 1),
    r,
    Paint()
      ..color = Colors.black.withValues(alpha: 0.18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
  );
  c.drawCircle(mid, r, Paint()..color = Colors.white);
  c.drawCircle(mid, r - 2.5, Paint()..color = _pinFill);

  final String label = '$count';
  final double size = switch (label.length) {
    1 || 2 => 15,
    3 => 14,
    4 => 13,
    _ => 12,
  };
  final TextPainter tp = TextPainter(
    text: TextSpan(
      text: label,
      style: TextStyle(
        fontFamily: PbText.family,
        fontSize: size,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.3,
        color: _onPin,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(c, mid - Offset(tp.width / 2, tp.height / 2));

  return _toIcon(rec, s, s);
}
