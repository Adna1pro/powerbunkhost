import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart'
    show BitmapDescriptor;

// Change these to restyle the "you are here" dot. Same blue as Google Maps,
// so it never looks like a charger pin (those are brown and mint).
const Color _dot = Color(0xFF4285F4); // Google blue
const Color _halo = Color(0x2E4285F4); // soft light-blue ring around the dot
const Color _beamNear = Color(0x804285F4);
const Color _beamFar = Color(0x004285F4);

/// Draws the "you are here" dot. With [beam] true it also draws a cone that
/// points UP; the map marker is then rotated to the phone's heading.
Future<BitmapDescriptor> buildMeMarkerIcon({required bool beam}) async {
  const double logical = 96;
  const double scale = 3; // draw at 3x so it stays sharp
  const double px = logical * scale;
  const Offset c = Offset(px / 2, px / 2);

  final ui.PictureRecorder rec = ui.PictureRecorder();
  final Canvas canvas = Canvas(rec);

  if (beam) {
    final Rect r = Rect.fromCircle(center: c, radius: px / 2 - 4);
    final Path cone = Path()
      ..moveTo(c.dx, c.dy)
      ..arcTo(r, (-90 - 36) * math.pi / 180, 72 * math.pi / 180, false)
      ..close();
    canvas.drawPath(
      cone,
      Paint()
        ..shader = ui.Gradient.radial(
          c,
          px / 2,
          const [_beamNear, _beamFar],
          const [0.15, 1.0],
        ),
    );
  }

  // Light-blue halo, like the accuracy circle in Google Maps.
  canvas.drawCircle(c, 44, Paint()..color = _halo);

  canvas.drawCircle(
    c.translate(0, 3),
    25,
    Paint()
      ..color = const Color(0x33000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
  );
  canvas.drawCircle(c, 24, Paint()..color = Colors.white);
  canvas.drawCircle(c, 17, Paint()..color = _dot);

  final ui.Image img =
  await rec.endRecording().toImage(px.toInt(), px.toInt());
  final ByteData? data = await img.toByteData(format: ui.ImageByteFormat.png);
  return BitmapDescriptor.bytes(
    data!.buffer.asUint8List(),
    width: logical,
    height: logical,
  );
}