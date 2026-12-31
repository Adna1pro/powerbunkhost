import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/map_style.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';

/// Real Google Map with a fixed centre pin. The user moves the map under it.
/// While [locked], a neutral panel covers the map (no fake place, no pin).
class LocationMap extends StatefulWidget {
  const LocationMap({
    super.key,
    required this.center,
    required this.moveSeq,
    required this.statusLabel,
    required this.statusDone,
    required this.onPinMoved,
    required this.onRecenter,
    this.showMyLocation = false,
    this.zoom = 17,
    this.locked = false,
    this.lockedMessage = 'Search your address to see the map',
  });

  final LatLng center;
  final int moveSeq;
  final String statusLabel;
  final bool statusDone;
  final ValueChanged<LatLng> onPinMoved;
  final VoidCallback onRecenter;

  /// Shows the blue "you are here" dot (only once permission is granted).
  final bool showMyLocation;

  /// 17 = street level. Smaller = wider view (used before a location is known).
  final double zoom;

  /// true = no real location yet: hide the pin and cover the map.
  final bool locked;
  final String lockedMessage;

  @override
  State<LocationMap> createState() => _LocationMapState();
}

class _LocationMapState extends State<LocationMap> {
  static const double _pinH = 54;

  GoogleMapController? _c;
  LatLng? _pending;
  late LatLng _last = widget.center;
  late LatLng? _expected = widget.center; // ignore our own camera moves
  bool _moving = false;

  @override
  void didUpdateWidget(covariant LocationMap old) {
    super.didUpdateWidget(old);
    if (old.moveSeq != widget.moveSeq) _goTo(widget.center);
  }

  bool _near(LatLng a, LatLng b) =>
      (a.latitude - b.latitude).abs() < 0.00005 &&
          (a.longitude - b.longitude).abs() < 0.00005;

  void _goTo(LatLng t) {
    _expected = t;
    final GoogleMapController? c = _c;
    if (c == null) {
      _pending = t;
      return;
    }
    c.animateCamera(CameraUpdate.newLatLngZoom(t, widget.zoom)).then((_) {
      if (mounted) setState(() => _moving = false);
    });
  }

  void _onCreated(GoogleMapController c) {
    _c = c;
    final LatLng? p = _pending;
    if (p != null) {
      _pending = null;
      c.moveCamera(CameraUpdate.newLatLngZoom(p, widget.zoom));
    }
  }

  void _onIdle() {
    if (mounted && _moving) setState(() => _moving = false);
    final LatLng? e = _expected;
    if (e != null && _near(_last, e)) return;
    widget.onPinMoved(_last);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 262,
      margin: const EdgeInsets.only(top: 14),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        boxShadow: [BoxShadow(color: PbColors.line, spreadRadius: 1)],
      ),
      child: Stack(
        children: [
          GoogleMap(
            initialCameraPosition:
            CameraPosition(target: widget.center, zoom: widget.zoom),
            onMapCreated: _onCreated,
            onCameraMoveStarted: () {
              if (!_moving) setState(() => _moving = true);
            },
            onCameraMove: (p) => _last = p.target,
            onCameraIdle: _onIdle,
            myLocationEnabled: widget.showMyLocation,
            style: pbMapStyle,
            zoomControlsEnabled: false,
            myLocationButtonEnabled: false,
            mapToolbarEnabled: false,
            compassEnabled: false,
            rotateGesturesEnabled: false,
            tiltGesturesEnabled: false,
            // Let the map win drags inside the scroll view.
            gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
              Factory<OneSequenceGestureRecognizer>(
                      () => EagerGestureRecognizer()),
            },
          ),

          // Cover while there is no real location: no fake place is shown.
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !widget.locked,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 250),
                opacity: widget.locked ? 1 : 0,
                child: Container(
                  color: PbColors.cream,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: PbColors.yellow,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(LucideIcons.mapPinOff300,
                            size: 24, color: PbColors.onBrand),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        widget.lockedMessage,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: PbText.family,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          height: 1.35,
                          color: PbColors.indigo,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Fixed centre pin: its tip sits exactly at the map centre.
          if (!widget.locked)
            IgnorePointer(
              child: Center(
                child: Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: _moving ? 8 : 14,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0x40000000),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    AnimatedPadding(
                      duration: const Duration(milliseconds: 150),
                      padding:
                      EdgeInsets.only(bottom: _pinH + (_moving ? 16 : 0)),
                      child: const CustomPaint(
                        size: Size(44, _pinH),
                        painter: _PinPainter(),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Status chip
          Positioned(
            top: 12,
            left: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: widget.locked ? PbColors.white : PbColors.cream,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color:
                      widget.statusDone ? PbColors.blue : PbColors.yellow,
                    ),
                  ),
                  const SizedBox(width: 7),
                  Text(
                    widget.statusLabel,
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: PbColors.indigo,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Re-centre button (also works as "try again" while locked)
          Positioned(
            right: 12,
            bottom: 12,
            child: Semantics(
              button: true,
              label: 'Use current location',
              child: GestureDetector(
                onTap: widget.onRecenter,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: PbColors.white,
                    shape: BoxShape.circle,
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x66000000),
                        blurRadius: 14,
                        offset: Offset(0, 6),
                        spreadRadius: -6,
                      ),
                    ],
                  ),
                  child: Icon(LucideIcons.locate300,
                      size: 20, color: PbColors.indigo),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The classic map pin: a black teardrop with a white centre dot (44 x 54).
/// Fixed colours with a white ring, like the charger pins, so it also reads
/// on the dark map.
class _PinPainter extends CustomPainter {
  const _PinPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final Path p = Path()
      ..moveTo(22, 52)
      ..cubicTo(22, 52, 3, 34, 3, 20)
      ..arcToPoint(const Offset(41, 20),
          radius: const Radius.circular(19), clockwise: true)
      ..cubicTo(41, 34, 22, 52, 22, 52)
      ..close();
    canvas.drawPath(
      p,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(p, Paint()..color = PbColors.pin);
    canvas.drawCircle(
        const Offset(22, 20), 6, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _PinPainter old) => false;
}