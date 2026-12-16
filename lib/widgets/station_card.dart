import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/station.dart';

/// Card for a public charging station: name, address, power, connectors,
/// ports, operator, distance, Save / Share / Report, Directions, and the
/// Open Charge Map credit.
class StationCard extends StatelessWidget {
  const StationCard({
    super.key,
    required this.station,
    required this.distance,
    required this.saved,
    required this.savedText,
    required this.onClose,
    required this.onDirections,
    required this.onSave,
    required this.onShare,
    required this.onReport,
    this.onRequest,
    this.onAddStop,
    this.embedded = false,
  });

  /// Trip mode: add this charger as a stop on the route.
  final VoidCallback? onAddStop;

  /// Drawn inside the bottom drawer: no card, no shadow.
  final bool embedded;

  /// Powerbunk chargers: ask the host to charge (the main action).
  final VoidCallback? onRequest;

  final Station station;
  final String distance;

  /// true = the host saved this station.
  final bool saved;

  /// Tag and label of the saved station, e.g. "Home · near the mall".
  final String savedText;
  final VoidCallback onClose;
  final VoidCallback onDirections;
  final VoidCallback onSave;
  final VoidCallback onShare;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context) {
    final Station s = station;
    final String? op = s.operator;
    final bool hasOp =
        op != null && op.isNotEmpty && !op.toLowerCase().contains('unknown');

    // Google Maps order: who and where, then the actions, then the specs.
    return Container(
      padding: embedded
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(16, 14, 8, 12),
      decoration: embedded
          ? null
          : BoxDecoration(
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
                        s.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: PbText.family,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: PbColors.indigo,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          distance,
                          if (hasOp) op,
                          if (s.address.isNotEmpty) s.address,
                        ].join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: PbText.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: 'Close',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onClose,
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(LucideIcons.x, size: 18, color: PbColors.muted),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 8),
              children: [
                if (onRequest != null) ...[
                  _ActionPill(
                    icon: LucideIcons.zap,
                    text: 'Request to charge',
                    primary: true,
                    onTap: onRequest!,
                  ),
                  const SizedBox(width: 8),
                ],
                if (onAddStop != null) ...[
                  _ActionPill(
                    icon: LucideIcons.plus,
                    text: 'Add stop',
                    primary: onRequest == null,
                    onTap: onAddStop!,
                  ),
                  const SizedBox(width: 8),
                ],
                _ActionPill(
                  icon: LucideIcons.navigation,
                  text: 'Directions',
                  primary: onRequest == null && onAddStop == null,
                  onTap: onDirections,
                ),
                const SizedBox(width: 8),
                _ActionPill(
                  icon: LucideIcons.bookmark,
                  text: saved
                      ? (savedText.isEmpty ? 'Saved' : 'Saved · $savedText')
                      : 'Save',
                  active: saved,
                  onTap: onSave,
                ),
                const SizedBox(width: 8),
                _ActionPill(
                  icon: LucideIcons.share2,
                  text: 'Share',
                  onTap: onShare,
                ),
              ],
            ),
          ),
          ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (s.isUnverified)
                    const _Chip(
                      icon: LucideIcons.circleAlert,
                      text: 'PB unverified station',
                    ),
                  if (s.liveStatus != null)
                    _Chip(icon: LucideIcons.circleDot, text: s.liveStatus!),
                  if (s.price != null)
                    _Chip(icon: LucideIcons.indianRupee, text: '${s.price}/kWh')
                  else if (!s.isPowerbunk)
                    const _Chip(
                      icon: LucideIcons.indianRupee,
                      text: 'Price not listed',
                    ),
                  if (s.hours?.label(DateTime.now()) case final String h)
                    _Chip(icon: LucideIcons.clock, text: h),
                  if (s.powerLabel != null)
                    _Chip(icon: LucideIcons.zap, text: s.powerLabel!),
                  if (s.connectors.isNotEmpty)
                    _Chip(icon: LucideIcons.plug, text: s.connectorsLabel),
                  if (s.ports > 0 && !s.isPowerbunk)
                    _Chip(
                      icon: LucideIcons.layoutGrid,
                      text: '${s.ports} ${s.ports == 1 ? 'port' : 'ports'}',
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              if (s.isOpenChargeMap)
                const Expanded(
                  child: Text(
                    'Data: Open Charge Map',
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: PbColors.muted,
                    ),
                  ),
                )
              else
                const Spacer(),
              Semantics(
                button: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onReport,
                  child: const Padding(
                    padding: EdgeInsets.fromLTRB(12, 8, 8, 4),
                    child: Text(
                      'Report a problem',
                      style: TextStyle(
                        fontFamily: PbText.family,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: PbColors.muted,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: PbColors.purpleTint,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: PbColors.blue),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: PbText.family,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: PbColors.indigo,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Outlined button-like pill: Save / Share / Report. [active] = filled.
class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.icon,
    required this.text,
    required this.onTap,
    this.active = false,
    this.primary = false,
  });

  final IconData icon;
  final String text;
  final VoidCallback onTap;
  final bool active;

  /// Filled black: the main action (Directions).
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: text,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: primary
                ? PbColors.ink
                : (active ? PbColors.backdrop : PbColors.white),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: primary || active ? PbColors.ink : PbColors.line,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: primary ? PbColors.white : PbColors.ink,
              ),
              const SizedBox(width: 6),
              // Sits in a horizontal list (unbounded width): cap, don't flex.
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: primary ? PbColors.white : PbColors.indigo,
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
