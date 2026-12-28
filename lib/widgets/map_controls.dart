import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show MapType;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// 46px round mint button for the right-hand map stack.
class MapControlButton extends StatelessWidget {
  const MapControlButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.child,
    this.active = false,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final Widget? child;

  /// Brand-coloured icon when a layer or traffic is switched on.
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: PbPressable(
        onTap: onTap,
        child: Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: PbColors.mintFill,
            shape: BoxShape.circle,
            border: Border.all(
              color: PbPalette.pick(Colors.white, PbColors.cardEdge),
              width: 2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x4014101F),
                blurRadius: 14,
                offset: Offset(0, 6),
                spreadRadius: -6,
              ),
            ],
          ),
          child: child ??
              Icon(
                icon,
                size: 20,
                color: active ? PbColors.blue : PbColors.indigo,
              ),
        ),
      ),
    );
  }
}

/// Compass needle. Orange end points to north, whatever the map rotation.
class MapCompassNeedle extends StatelessWidget {
  const MapCompassNeedle({super.key, required this.bearing});

  final double bearing;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -bearing * math.pi / 180,
      child: const CustomPaint(
        size: Size(22, 22),
        painter: _NeedlePainter(),
      ),
    );
  }
}

class _NeedlePainter extends CustomPainter {
  const _NeedlePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width, h = size.height;
    final Path north = Path()
      ..moveTo(w / 2, 0)
      ..lineTo(w * 0.82, h / 2)
      ..lineTo(w * 0.18, h / 2)
      ..close();
    final Path south = Path()
      ..moveTo(w / 2, h)
      ..lineTo(w * 0.82, h / 2)
      ..lineTo(w * 0.18, h / 2)
      ..close();
    canvas.drawPath(south, Paint()..color = PbColors.ink.withAlpha(0x4D));
    canvas.drawPath(north, Paint()..color = PbColors.yellow);
  }

  @override
  bool shouldRepaint(covariant _NeedlePainter old) => true; // colours follow the theme
}

/// Bottom sheet with the map type tiles and the traffic switch.
Future<void> showMapLayersSheet(
    BuildContext context, {
      required MapType type,
      required bool traffic,
      required ValueChanged<MapType> onType,
      required ValueChanged<bool> onTraffic,
    }) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: PbColors.sheet,
    shape: const RoundedRectangleBorder(
      borderRadius:
      BorderRadius.vertical(top: Radius.circular(PbRadii.sheetTop)),
    ),
    builder: (ctx) {
      MapType t = type;
      bool tr = traffic;
      return StatefulBuilder(
        builder: (ctx, setLocal) {
          final double bottom = MediaQuery.of(ctx).padding.bottom;
          Widget tile(MapType v, String name, IconData icon) {
            final bool on = t == v;
            return Expanded(
              child: PbPressable(
                onTap: () {
                  setLocal(() => t = v);
                  onType(v);
                },
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: PbMotion.quick,
                      height: 60,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: on ? PbColors.purpleTint : PbColors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: on ? PbColors.blue : PbColors.line,
                          width: on ? 2 : 1,
                        ),
                      ),
                      child: Icon(icon,
                          size: 24,
                          color: on ? PbColors.blue : PbColors.indigo),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      name,
                      style: TextStyle(
                        fontFamily: PbText.family,
                        fontSize: 13,
                        fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                        color: on ? PbColors.blue : PbColors.indigo,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return Padding(
            padding: EdgeInsets.fromLTRB(24, 14, 24, 24 + bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: PbColors.line,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Map type',
                  style: TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: PbColors.indigo,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    tile(MapType.normal, 'Default', LucideIcons.map),
                    const SizedBox(width: 10),
                    tile(MapType.satellite, 'Satellite', LucideIcons.satellite),
                    const SizedBox(width: 10),
                    tile(MapType.terrain, 'Terrain', LucideIcons.mountain),
                    const SizedBox(width: 10),
                    tile(MapType.hybrid, 'Hybrid', LucideIcons.layers),
                  ],
                ),
                const SizedBox(height: 18),
                Container(height: 1, color: PbColors.line),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Live traffic',
                        style: TextStyle(
                          fontFamily: PbText.family,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: PbColors.indigo,
                        ),
                      ),
                    ),
                    Switch(
                      value: tr,
                      thumbColor: WidgetStatePropertyAll(PbColors.white),
                      trackOutlineColor:
                      const WidgetStatePropertyAll(Colors.transparent),
                      trackColor: WidgetStateProperty.resolveWith(
                            (s) => s.contains(WidgetState.selected)
                            ? PbColors.blue
                            : PbColors.line,
                      ),
                      onChanged: (v) {
                        setLocal(() => tr = v);
                        onTraffic(v);
                      },
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    },
  );
}