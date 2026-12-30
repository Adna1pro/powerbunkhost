import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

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
    required this.onStreetView,
    this.onRequest,
    this.onAddStop,
    this.embedded = false,
    this.photos,
  });

  /// Pictures of the place, under its name.
  final Widget? photos;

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
  final VoidCallback onStreetView;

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
                        style: TextStyle(
                          fontFamily: PbText.family,
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.3,
                          color: PbColors.indigo,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          distance,
                          if (hasOp) op,
                          if (s.displayAddress.isNotEmpty) s.displayAddress,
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
                child: PbPressable(
                  onTap: onClose,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      LucideIcons.x300,
                      size: 18,
                      color: PbColors.muted,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (photos != null) ...[const SizedBox(height: 12), photos!],
          const SizedBox(height: 12),
          // Wraps onto a second line on narrow phones instead of cutting
          // "Share" off at the card edge. (C1)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (onRequest != null) ...[
                  _ActionPill(
                    icon: LucideIcons.zap300,
                    text: 'Request to charge',
                    primary: true,
                    onTap: onRequest!,
                  ),
                ],
                if (onAddStop != null) ...[
                  _ActionPill(
                    icon: LucideIcons.plus300,
                    text: 'Add stop',
                    primary: onRequest == null,
                    onTap: onAddStop!,
                  ),
                ],
                _ActionPill(
                  icon: LucideIcons.navigation300,
                  text: 'Directions',
                  primary: onRequest == null && onAddStop == null,
                  onTap: onDirections,
                ),
                _ActionPill(
                  icon: LucideIcons.bookmark300,
                  text: saved
                      ? (savedText.isEmpty ? 'Saved' : 'Saved · $savedText')
                      : 'Save',
                  active: saved,
                  onTap: onSave,
                ),
                _ActionPill(
                  icon: LucideIcons.share2300,
                  text: 'Share',
                  onTap: onShare,
                ),
                _ActionPill(
                  icon: LucideIcons.personStanding300,
                  text: 'Street View',
                  onTap: onStreetView,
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
                      icon: LucideIcons.circleAlert300,
                      text: 'PB unverified station',
                    ),
                  if (s.liveStatus != null)
                    _Chip(icon: LucideIcons.circleDot300, text: s.liveStatus!),
                  // No "Price not listed": most stations don't share a
                  // price, so the line only added noise. (M7)
                  if (s.price != null)
                    _Chip(
                      icon: LucideIcons.indianRupee300,
                      text: '${s.price}/kWh',
                    ),
                  if (s.hours?.label(DateTime.now()) case final String h)
                    _Chip(icon: LucideIcons.clock300, text: h),
                  if (s.powerLabel != null)
                    _Chip(icon: LucideIcons.zap300, text: s.powerLabel!),
                  if (s.connectors.isNotEmpty)
                    _Chip(icon: LucideIcons.plug300, text: s.connectorsLabel),
                  if (s.ports > 0 && !s.isPowerbunk)
                    _Chip(
                      icon: LucideIcons.layoutGrid300,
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
                Expanded(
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
                child: PbPressable(
                  onTap: onReport,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 8, 4),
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
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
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

  /// Filled: the main action (Directions).
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: text,
      child: PbPressable(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: primary
                ? PbColors.brand
                : (active ? PbColors.backdrop : PbColors.white),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: primary || active ? PbColors.brand : PbColors.line,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: primary ? PbColors.onBrand : PbColors.ink,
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
                    fontWeight: FontWeight.w600,
                    color: primary ? PbColors.onBrand : PbColors.indigo,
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
