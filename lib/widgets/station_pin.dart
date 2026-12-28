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

/// The pins of one theme: flat, soft colours that stay quiet on the map.
/// They are drawn once into images, so the Charge tab draws them again when
/// the theme changes.
Color get _pinFill =>
    PbPalette.pick(const Color(0xFF7C6859), const Color(0xFF6B5D53));
Color get _pinFree =>
    PbPalette.pick(const Color(0xFF4F9A82), const Color(0xFF5C9482));
Color get _pinBusy =>
    PbPalette.pick(const Color(0xFFC4BCB4), const Color(0xFF3F3A36));
Color get _pinRing =>
    PbPalette.pick(const Color(0xFFFFFFFF), const Color(0xFF0D0C0C));

/// Where the pin's tip is inside its image. The image has clear space
/// around the small pin, so it stays easy to tap.
const Offset kPinAnchor = Offset(0.5, 0.94);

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

/// The charger pin: a small flat map pin with a bolt and a hairline ring.
/// Green = a port is free now, soft brown = a normal charger, pale = all
/// ports in use ([busy]). [selected] is the brand colour and a little
/// larger; [stop] puts the trip stop number in place of the bolt.
Future<BitmapDescriptor> buildStationPinIcon({
  bool selected = false,
  bool free = false,
  bool busy = false,
  int? stop,
}) async {
  final double k = selected ? 1.0 : 0.72;
  final Color fill = selected || stop != null
      ? PbColors.brand
      : (free ? _pinFree : (busy ? _pinBusy : _pinFill));
  final Color mark = selected || stop != null
      ? PbColors.onBrand
      : const Color(0xFFFFFFFF);
  final double w = math.max(44, 40 * k), h = math.max(44, 52 * k);
  final ui.PictureRecorder rec = ui.PictureRecorder();
  final Canvas c = Canvas(rec)
    ..scale(_scale)
    // The tip (20, 49) lands on kPinAnchor.
    ..translate(w * kPinAnchor.dx - 20 * k, h * kPinAnchor.dy - 49 * k)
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

  c.drawPath(
    pin,
    Paint()
      ..color = _pinRing
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4 / k
      ..strokeJoin = StrokeJoin.round,
  );
  c.drawPath(pin, Paint()..color = fill);

  if (stop != null) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: '$stop',
        style: TextStyle(
          fontFamily: PbText.family,
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: mark,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, mid - Offset(tp.width / 2, tp.height / 2));
  } else {
    // Lightning bolt, centred in the head.
    final Path bolt = Path()
      ..moveTo(21.2, 11)
      ..lineTo(14.8, 19.6)
      ..lineTo(19.2, 19.6)
      ..lineTo(18.4, 25)
      ..lineTo(25, 16.4)
      ..lineTo(20.5, 16.4)
      ..close();
    c.drawPath(bolt, Paint()..color = mark);
  }
  return _toIcon(rec, w, h);
}

/// Soft brown circle with a number: [count] stations close together.
Future<BitmapDescriptor> buildClusterIcon(int count) async {
  // The bubble grows a little with the number, so the full count fits.
  final double r = clusterBubbleRadius(count);
  final double s = 2 * r + 4; // a little air around it
  final ui.PictureRecorder rec = ui.PictureRecorder();
  final Canvas c = Canvas(rec)..scale(_scale);
  final Offset mid = Offset(s / 2, s / 2);

  c.drawCircle(mid, r, Paint()..color = _pinRing);
  c.drawCircle(mid, r - 1.5, Paint()..color = _pinFill);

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
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
        color: const Color(0xFFFFFFFF),
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(c, mid - Offset(tp.width / 2, tp.height / 2));

  return _toIcon(rec, s, s);
}
