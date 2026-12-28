import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/charge/charge_models.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// Small rounded label, e.g. "Public station".
class ChargePill extends StatelessWidget {
  const ChargePill({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: PbColors.purpleTint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: PbText.family,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: PbColors.blue,
        ),
      ),
    );
  }
}

/// Card shown after picking a search result: name, address, distance and a
/// Directions button.
class ChargePlaceCard extends StatelessWidget {
  const ChargePlaceCard({
    super.key,
    required this.picked,
    required this.distance,
    required this.onClose,
    required this.onDirections,
  });

  final PickedPlace picked;
  final String? distance;
  final VoidCallback onClose;
  final VoidCallback onDirections;

  @override
  Widget build(BuildContext context) {
    final String line = [
      if (picked.subtitle.isNotEmpty) picked.subtitle,
      if (distance != null) distance!,
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x3314101F),
            blurRadius: 20,
            offset: Offset(0, 8),
            spreadRadius: -4,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        picked.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: PbText.family,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: PbColors.indigo,
                        ),
                      ),
                      if (line.isNotEmpty)
                        Text(
                          line,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: PbText.bodySmall,
                        ),
                    ],
                  ),
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onClose,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Icon(LucideIcons.x, size: 18, color: PbColors.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: PbButton(
              label: 'Directions',
              icon: LucideIcons.navigation,
              gradient: true,
              onPressed: onDirections,
            ),
          ),
        ],
      ),
    );
  }
}

class ChargeSheetHandle extends StatelessWidget {
  const ChargeSheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 44,
        height: 5,
        decoration: BoxDecoration(
          color: PbColors.line,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }
}

/// 40px round button used inside the floating search bar.
class ChargeBarButton extends StatelessWidget {
  const ChargeBarButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: filled ? PbColors.yellow : PbColors.white,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: 20,
            color: filled ? PbColors.onBrand : PbColors.indigo,
          ),
        ),
      ),
    );
  }
}

/// One row of the nearby list. [mine] = my charger (orange number),
/// otherwise a public station (purple number).
/// One row of the nearby list, Google Maps style: name and distance on the
/// first line, the specs a driver decides on (power, plugs, ports) below.
/// Shown as a tappable card with a plug tile on the left.
class ChargeRowCard extends StatelessWidget {
  const ChargeRowCard({
    super.key,
    required this.name,
    required this.meta,
    required this.distance,
    required this.selected,
    required this.onTap,
    this.tag,
    this.onOpen,
    this.trailing,
  });

  /// A small action at the end, e.g. "+ Stop" on the route list.
  final Widget? trailing;

  final String name;

  /// e.g. "50 kW · CCS2, Type 2 · 2 ports"
  final String meta;
  final String distance;
  final bool selected;
  final VoidCallback onTap;

  /// Small label after the specs, e.g. the host's charger status.
  final Widget? tag;

  /// Set = a chevron that opens the item.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    // A card, not a list line: border, soft shadow, a plug tile on the
    // left, a chevron on the right and a press effect, so each charger
    // reads as something to tap.
    return Semantics(
      button: true,
      selected: selected,
      child: PbPressable(
        onTap: onTap,
        scale: 0.98,
        child: AnimatedContainer(
          duration: PbMotion.card,
          padding: EdgeInsets.fromLTRB(
            12,
            12,
            onOpen != null || trailing != null ? 4 : 12,
            12,
          ),
          decoration: BoxDecoration(
            color: selected ? PbColors.backdrop : PbColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? PbColors.brand : PbColors.line,
              width: selected ? 1.5 : 1,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x0F000000),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: selected ? PbColors.brand : PbColors.backdrop,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  LucideIcons.zap,
                  size: 20,
                  color: selected ? PbColors.onBrand : PbColors.ink,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: PbText.family,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.2,
                              color: PbColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          distance,
                          style: PbText.bodySmall.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PbText.bodySmall.copyWith(fontSize: 13.5),
                          ),
                        ),
                        if (tag != null) ...[const SizedBox(width: 8), tag!],
                      ],
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 10), trailing!],
              if (onOpen != null)
                Semantics(
                  button: true,
                  label: 'Open charger',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onOpen,
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Icon(
                        LucideIcons.chevronRight,
                        size: 20,
                        color: PbColors.muted,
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

/// "+ Stop" / "✓ Stop" on the route list.
class ChargeStopButton extends StatelessWidget {
  const ChargeStopButton({super.key, required this.on, required this.onTap});

  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      label: on ? 'Remove stop' : 'Add as stop',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: PbMotion.quick,
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: on ? PbColors.brand : PbColors.white,
            borderRadius: BorderRadius.circular(PbRadii.chip),
            border: Border.all(color: PbColors.brand, width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                on ? LucideIcons.check : LucideIcons.plus,
                size: 15,
                color: on ? PbColors.onBrand : PbColors.ink,
              ),
              const SizedBox(width: 4),
              Text(
                'Stop',
                style: TextStyle(
                  fontFamily: PbText.family,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: on ? PbColors.onBrand : PbColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Outlined mini label, e.g. "Unverified".
class ChargeTag extends StatelessWidget {
  const ChargeTag(this.text, {super.key, this.strong = false});

  final String text;

  /// Brown label (Powerbunk chargers) instead of grey outline.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: strong ? PbColors.brand : null,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: strong ? PbColors.brand : PbColors.line),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: PbText.family,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: strong ? PbColors.onBrand : PbColors.muted,
        ),
      ),
    );
  }
}

class ChargeAddDashed extends StatelessWidget {
  const ChargeAddDashed({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Add new charger',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: CustomPaint(
          painter: ChargeDashedRRect(color: PbColors.blue, radius: 20),
          child: Container(
            height: 56,
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.plus, size: 20, color: PbColors.blue),
                const SizedBox(width: 8),
                Text(
                  'Add new charger',
                  style: TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: PbColors.blue,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ChargeDashedRRect extends CustomPainter {
  const ChargeDashedRRect({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.75),
          Radius.circular(radius),
        ),
      );
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final metric in path.computeMetrics()) {
      double d = 0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
        d += 10;
      }
    }
  }

  @override
  bool shouldRepaint(covariant ChargeDashedRRect old) =>
      old.color != color || old.radius != radius;
}

class ChargeProfileButton extends StatelessWidget {
  const ChargeProfileButton({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String? photo = FirebaseAuth.instance.currentUser?.photoURL;
    final Widget fallback = ChargeBarButton(
      icon: LucideIcons.user,
      label: 'Profile',
      onTap: onTap,
      filled: true,
    );
    if (photo == null || photo.isEmpty) return fallback;
    return Semantics(
      button: true,
      label: 'Profile',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ClipOval(
          child: Image.network(
            photo,
            width: 40,
            height: 40,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => fallback,
          ),
        ),
      ),
    );
  }
}

/// Slim bar under the filters while the driver has a request going:
/// "● Waiting for host · Phoenix bay ›". Tap for the full status.
class ChargeRequestBanner extends StatelessWidget {
  const ChargeRequestBanner({
    super.key,
    required this.request,
    required this.onTap,
  });

  final ChargeRequest request;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool ok = request.status == RequestStatus.accepted;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: ok ? PbColors.brand : PbColors.white,
            borderRadius: BorderRadius.circular(PbRadii.chip),
            border: Border.all(color: PbColors.brand),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1A0A0A0A),
                blurRadius: 10,
                offset: Offset(0, 3),
                spreadRadius: -3,
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(
                ok ? LucideIcons.circleCheck : LucideIcons.clock,
                size: 16,
                color: ok ? PbColors.onBrand : PbColors.ink,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${request.statusLabel} · ${request.chargerName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: ok ? PbColors.onBrand : PbColors.ink,
                  ),
                ),
              ),
              Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: ok ? PbColors.onBrand : PbColors.ink,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
