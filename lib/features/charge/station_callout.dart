import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// Height of the selected pin (tip to top), logical px.
const double kSelectedPinHeight = 52;

/// Room the map keeps above the selected pin for the callout.
const double kCalloutRoom = 196;

/// The picked charger's card, drawn on the map right above its pin, with a
/// small pointer down to it. Pops up from the pin; the Charge tab moves it
/// with the pin while the map moves.
class StationCallout extends StatelessWidget {
  const StationCallout({
    super.key,
    required this.station,
    required this.distance,
    required this.pointerX,
    required this.onClose,
    required this.onDirections,
    required this.onDetails,
    this.saved = false,
    this.onSave,
    this.onRequest,
    this.onAddStop,
    this.isStop = false,
  });

  final Station station;
  final String? distance;

  /// Where the pointer sits, from the card's left edge (follows the pin
  /// when the card is pushed in from a screen edge).
  final double pointerX;
  final VoidCallback onClose;
  final VoidCallback onDirections;
  final VoidCallback onDetails;
  final bool saved;
  final VoidCallback? onSave;
  final VoidCallback? onRequest;
  final VoidCallback? onAddStop;
  final bool isStop;

  @override
  Widget build(BuildContext context) {
    final Station s = station;
    final String? live = s.liveStatus;
    final bool good =
        live != null &&
        (live.contains('free') || live == 'Available') &&
        !live.startsWith('0 ');
    final String? hours = s.hours?.label(DateTime.now());
    final String meta = [
      if (distance != null) distance!,
      if (live != null) live else if (hours != null) hours,
    ].join(' · ');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The whole card opens the details; its buttons keep their own job.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true, // the "More details" button says it
          onTap: onDetails,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            decoration: BoxDecoration(
              color: PbColors.white,
              borderRadius: BorderRadius.circular(22),
              boxShadow: PbColors.floatShadow,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          s.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: PbText.family,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.2,
                            color: PbColors.ink,
                          ),
                        ),
                      ),
                    ),
                    _IconBtn(
                      icon: LucideIcons.x300,
                      label: 'Close',
                      onTap: onClose,
                    ),
                  ],
                ),
                if (meta.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Row(
                      children: [
                        if (live != null) ...[
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: good ? PbColors.freeDot : PbColors.muted,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PbText.bodySmall.copyWith(fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      if (s.isUnverified)
                        const _Fact(
                          icon: LucideIcons.circleAlert300,
                          text: 'PB unverified station',
                        ),
                      if (s.powerLabel case final String p)
                        _Fact(icon: LucideIcons.zap300, text: p),
                      if (s.connectors.isNotEmpty)
                        _Fact(
                          icon: LucideIcons.plug300,
                          text: s.connectors.length > 2
                              ? '${s.connectors.take(2).join(', ')} +${s.connectors.length - 2}'
                              : s.connectorsLabel,
                        ),
                      // Price only when known. (M7)
                      if (s.price != null)
                        _Fact(
                          icon: LucideIcons.indianRupee300,
                          text: '${s.price}/kWh',
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: _Action(
                          icon: LucideIcons.navigation300,
                          label: 'Directions',
                          // During a trip the main action is Add stop.
                          dark: onAddStop == null || isStop,
                          onTap: onDirections,
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (onRequest != null || onAddStop != null || isStop)
                        Expanded(
                          child: _Action(
                            icon: onRequest != null
                                ? LucideIcons.plugZap300
                                : (isStop
                                      ? LucideIcons.minus300
                                      : LucideIcons.plus300),
                            label: onRequest != null
                                ? 'Request'
                                : (isStop ? 'Remove stop' : 'Add stop'),
                            dark:
                                onRequest == null &&
                                onAddStop != null &&
                                !isStop,
                            onTap: onRequest ?? onAddStop,
                          ),
                        )
                      else
                        _Square(
                          icon: saved
                              ? LucideIcons.bookmarkCheck300
                              : LucideIcons.bookmark300,
                          label: saved ? 'Saved' : 'Save',
                          on: saved,
                          onTap: onSave,
                        ),
                      const SizedBox(width: 8),
                      _Square(
                        icon: LucideIcons.chevronsUp300,
                        label: 'More details',
                        onTap: onDetails,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        // Pointer down to the pin.
        Transform.translate(
          offset: Offset(pointerX - 9, -1),
          child: CustomPaint(size: const Size(18, 10), painter: _Pointer()),
        ),
      ],
    );
  }
}

class _Pointer extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Path p = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2 + 2, size.height - 1.5)
      ..quadraticBezierTo(
        size.width / 2,
        size.height,
        size.width / 2 - 2,
        size.height - 1.5,
      )
      ..close();
    canvas.drawPath(p, Paint()..color = PbColors.white);
  }

  @override
  bool shouldRepaint(_Pointer old) => true; // colours follow the theme
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 16),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: PbColors.muted),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              fontFamily: PbText.family,
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: PbColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.dark = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final Color fg = dark ? PbColors.onBrand : PbColors.ink;
    return Semantics(
      button: true,
      child: PbPressable(
        onTap: onTap,
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: dark ? PbColors.brand : PbColors.backdrop,
            borderRadius: BorderRadius.circular(PbRadii.chip),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 6),
              // Shrinks with large text: "Directi…" is not a button name.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Square extends StatelessWidget {
  const _Square({
    required this.icon,
    required this.label,
    required this.onTap,
    this.on = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool on;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: PbPressable(
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: on ? PbColors.mintTint : PbColors.backdrop,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: 17,
            color: on ? PbColors.mintInk : PbColors.ink,
          ),
        ),
      ),
    );
  }
}

class _IconBtn extends StatelessWidget {
  const _IconBtn({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: PbPressable(
        onTap: onTap,
        child: SizedBox(
          width: 36,
          height: 30,
          child: Icon(icon, size: 17, color: PbColors.muted),
        ),
      ),
    );
  }
}

/// Places the callout above a pin at [pin] (pin tip, map coordinates),
/// clamped inside the map with [margin], and returns its left edge and the
/// pointer's offset inside it.
({double left, double pointerX}) calloutPlacement({
  required double pinX,
  required double width,
  required double mapWidth,
  double margin = 16,
}) {
  final double left = (pinX - width / 2).clamp(
    margin,
    math.max(margin, mapWidth - width - margin),
  );
  final double pointerX = (pinX - left).clamp(22.0, width - 22.0);
  return (left: left, pointerX: pointerX);
}

/// Pops [child] up out of its pointer (a small rise, scale and fade, with a
/// light overshoot) and fades it away again when [visible] turns false.
class CalloutPop extends StatefulWidget {
  const CalloutPop({
    super.key,
    required this.visible,
    required this.pointer,
    required this.child,
    this.onHidden,
  });

  final bool visible;

  /// The pointer's spot along the bottom edge, -1 (left) to 1 (right).
  final double pointer;
  final Widget child;

  /// Called once the fade-out ends.
  final VoidCallback? onHidden;

  @override
  State<CalloutPop> createState() => _CalloutPopState();
}

class _CalloutPopState extends State<CalloutPop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
    reverseDuration: const Duration(milliseconds: 170),
  );
  late final CurvedAnimation _pop = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutBack,
    reverseCurve: Curves.easeIn,
  );
  late final CurvedAnimation _fade = CurvedAnimation(
    parent: _c,
    curve: const Interval(0, 0.55, curve: Curves.easeOut),
    reverseCurve: Curves.easeIn,
  );

  @override
  void initState() {
    super.initState();
    if (widget.visible) _c.forward();
  }

  @override
  void didUpdateWidget(CalloutPop old) {
    super.didUpdateWidget(old);
    if (widget.visible == old.visible) return;
    if (widget.visible) {
      _c.forward();
    } else {
      // Not called if it pops back in before the fade ends.
      _c.reverse().then((_) {
        if (mounted && !widget.visible) widget.onHidden?.call();
      });
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    _fade.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !widget.visible,
      child: FadeTransition(
        opacity: _fade,
        child: AnimatedBuilder(
          animation: _pop,
          builder: (context, child) => Transform.translate(
            offset: Offset(0, 10 * (1 - _pop.value)),
            child: Transform.scale(
              scale: 0.82 + 0.18 * _pop.value,
              alignment: Alignment(widget.pointer, 1),
              child: child,
            ),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

// ---------- map maths (Web Mercator, 256 px tiles) ----------
// Google Maps lays the world out 256 logical px wide at zoom 0, on Android
// and iOS alike. Tilt is off in the app, so this is exact.

double _worldSize(double zoom) => 256 * math.pow(2, zoom).toDouble();

Offset _world(LatLng p, double zoom) {
  final double s = _worldSize(zoom);
  final double sinLat = math
      .sin(p.latitude * math.pi / 180)
      .clamp(-0.9999, 0.9999);
  return Offset(
    (p.longitude + 180) / 360 * s,
    (0.5 - math.log((1 + sinLat) / (1 - sinLat)) / (4 * math.pi)) * s,
  );
}

LatLng _unworld(Offset w, double zoom) {
  final double s = _worldSize(zoom);
  final double n = math.pi - 2 * math.pi * w.dy / s;
  final double lat =
      180 / math.pi * math.atan((math.exp(n) - math.exp(-n)) / 2);
  double lng = w.dx / s * 360 - 180;
  if (lng > 180) lng -= 360;
  if (lng < -180) lng += 360;
  return LatLng(lat, lng);
}

Offset _rotate(Offset v, double degrees) {
  final double r = degrees * math.pi / 180;
  final double c = math.cos(r), s = math.sin(r);
  return Offset(v.dx * c - v.dy * s, v.dx * s + v.dy * c);
}

/// Where [p] is drawn on the map, in logical px from its top-left.
/// [centre] = the middle of the map's padded area (where the camera target
/// is drawn).
Offset mapScreenOf(LatLng p, CameraPosition cam, Offset centre) {
  final double s = _worldSize(cam.zoom);
  final Offset d = _world(p, cam.zoom) - _world(cam.target, cam.zoom);
  double dx = d.dx;
  if (dx > s / 2) dx -= s;
  if (dx < -s / 2) dx += s;
  return centre + _rotate(Offset(dx, d.dy), -cam.bearing);
}

/// The camera target that draws [p] at screen point [at], for [zoom] and
/// [bearing]. Lets one smooth camera move land a pin exactly where we want.
LatLng cameraTargetFor(
  LatLng p,
  Offset at, {
  required double zoom,
  required double bearing,
  required Offset centre,
}) {
  return _unworld(_world(p, zoom) - _rotate(at - centre, bearing), zoom);
}
