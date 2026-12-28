import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/charge/charge_models.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';
import 'package:powerbunkhost/widgets/pb_tap_card.dart';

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
              PbPressable(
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
      child: PbPressable(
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

/// One charger in the nearby, saved and route lists: name first, then the
/// specs a driver decides on (free now, distance, power, plugs).
///
/// It is drawn as a button, not a list line: a thick lower edge, a mint icon
/// tile and a filled arrow. While touched it sinks onto its edge, turns
/// mint, and the arrow moves forward.
class ChargeRowCard extends StatelessWidget {
  const ChargeRowCard({
    super.key,
    required this.name,
    required this.meta,
    required this.distance,
    required this.selected,
    required this.onTap,
    this.icon = LucideIcons.zap,
    this.tag,
    this.nameTag,
    this.arrow = true,
    this.onOpen,
    this.trailing,
  });

  /// A small action at the end, e.g. "+ Stop" on the route list.
  final Widget? trailing;

  final String name;
  final IconData icon;

  /// e.g. "50 kW · CCS2, Type 2 · 2 ports"
  final String meta;

  /// Shown in bold before [meta]; empty hides it.
  final String distance;
  final bool selected;
  final VoidCallback onTap;

  /// Small label before the distance: free ports, or the host's status.
  final Widget? tag;

  /// Small label after the name, e.g. "Powerbunk".
  final Widget? nameTag;

  /// Shows the arrow button on the right.
  final bool arrow;

  /// Set = the arrow does something else than the card itself.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: PbTapCard(
        onTap: onTap,
        selected: selected,
        padding: EdgeInsets.fromLTRB(12, 12, arrow ? 4 : 12, 12),
        builder: (context, lit, pressed) => Row(
          children: [
            PbIconTile(icon, lit: lit),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: PbText.family,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            color: PbColors.ink,
                          ),
                        ),
                      ),
                      if (nameTag != null) ...[
                        const SizedBox(width: 7),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 96),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: nameTag,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  if (_stacked) ...[
                    // Wraps instead of overflowing when the phone's text is large.
                    Wrap(
                      spacing: 7,
                      runSpacing: 3,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [tag!, _line(distance, '')],
                    ),
                    const SizedBox(height: 4),
                    _line('', meta),
                  ] else
                    Row(
                      children: [
                        if (tag != null) ...[tag!, const SizedBox(width: 7)],
                        Flexible(child: _line(distance, meta)),
                      ],
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
            if (arrow) _arrow(pressed),
          ],
        ),
      ),
    );
  }

  /// A long spec line gets its own row under the label, so the plug type is
  /// never cut off.
  bool get _stacked => tag != null && meta.length > 12;

  Widget _line(String bold, String rest) => Text.rich(
    TextSpan(
      children: [
        if (bold.isNotEmpty)
          TextSpan(
            text: bold,
            style: TextStyle(fontWeight: FontWeight.w700, color: PbColors.ink),
          ),
        if (bold.isNotEmpty && rest.isNotEmpty) const TextSpan(text: ' · '),
        TextSpan(text: rest),
      ],
    ),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: PbText.bodySmall.copyWith(fontSize: 13),
  );

  Widget _arrow(bool pressed) {
    final Widget button = Padding(
      padding: const EdgeInsets.all(8),
      child: PbArrow(pressed: pressed, filled: true),
    );
    if (onOpen == null) return button;
    return Semantics(
      button: true,
      label: 'Open charger',
      child: PbPressable(onTap: onOpen, child: button),
    );
  }
}

/// "● 1 of 2 free" in mint, or "All in use" in grey.
class ChargeLiveBadge extends StatelessWidget {
  const ChargeLiveBadge({super.key, required this.text, required this.free});

  final String text;
  final bool free;

  @override
  Widget build(BuildContext context) {
    final Color fg = free ? PbColors.mintInk : PbColors.muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: free ? PbColors.mintTint : PbColors.backdrop,
        borderRadius: BorderRadius.circular(PbRadii.chip),
        border: Border.all(
          color: free ? fg.withValues(alpha: 0.25) : Colors.transparent,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (free) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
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
      child: PbPressable(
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
      child: PbPressable(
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
      child: PbPressable(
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
      child: PbPressable(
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
