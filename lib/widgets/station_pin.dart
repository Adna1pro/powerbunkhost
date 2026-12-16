// lib/widgets/station_pin.dart
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:powerbunkhost/core/tokens.dart';

/// Icons for the station layer, drawn in code (no image files needed).
/// Drawn at 3x so they stay sharp on high-density screens.
const double _scale = 3;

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

/// One black teardrop with a white centre. Used for every charger:
/// public stations and my own hosted chargers.
Future<BitmapDescriptor> buildStationPinIcon() async {
  const double w = 36, h = 46;
  final ui.PictureRecorder rec = ui.PictureRecorder();
  final Canvas c = Canvas(rec)..scale(_scale);

  final Path head = Path()
    ..addOval(Rect.fromCircle(center: const Offset(18, 18), radius: 16));
  final Path tail = Path()
    ..moveTo(8, 28)
    ..lineTo(18, 45)
    ..lineTo(28, 28)
    ..close();
  final Path pin = Path.combine(PathOperation.union, head, tail);

  c.drawShadow(pin, const Color(0xFF000000), 2, true);
  c.drawPath(pin, Paint()..color = PbColors.ink);
  c.drawCircle(const Offset(18, 18), 6.5, Paint()..color = Colors.white);
  return _toIcon(rec, w, h);
}

/// Black circle with a white number: [count] stations close together.
Future<BitmapDescriptor> buildClusterIcon(int count) async {
  const double s = 48;
  final ui.PictureRecorder rec = ui.PictureRecorder();
  final Canvas c = Canvas(rec)..scale(_scale);
  const Offset mid = Offset(s / 2, s / 2);

  c.drawCircle(mid, 22, Paint()..color = PbColors.ink);
  c.drawCircle(
    mid,
    22,
    Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3,
  );

  final String label = count > 99 ? '99+' : '$count';
  final TextPainter tp = TextPainter(
    text: TextSpan(
      text: label,
      style: TextStyle(
        fontFamily: PbText.family,
        fontSize: label.length > 2 ? 14 : 18,
        fontWeight: FontWeight.w800,
        color: Colors.white,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(c, mid - Offset(tp.width / 2, tp.height / 2));

  return _toIcon(rec, s, s);
}