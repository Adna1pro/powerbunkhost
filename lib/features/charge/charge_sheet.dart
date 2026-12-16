import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/charge/charge_models.dart';
import 'package:powerbunkhost/features/charge/charge_widgets.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/features/charge/charge_filters.dart';
import 'package:powerbunkhost/models/home_data.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/widgets/charger_status_badge.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/saved_widgets.dart';

/// The "Chargers nearby" sheet: Saved toggle, loading / error / empty
/// states, and the list. It only draws things. The Charge tab decides
/// what to pass in.
class ChargeSheet extends StatelessWidget {
  const ChargeSheet({
    super.key,
    required this.scrollController,
    required this.data,
    required this.items,
    required this.showSaved,
    required this.savedCount,
    required this.savedRows,
    required this.hasOrigin,
    required this.stationsLoading,
    required this.stationsError,
    required this.stationCount,
    required this.listLimit,
    required this.originIsMe,
    required this.selectedId,
    required this.onModeChanged,
    required this.onRetry,
    required this.onFocusCharger,
    required this.onOpenCharger,
    required this.onPickStation,
    required this.onAdd,
    this.filtered = false,
    this.sortLine,
    this.stopIds,
    this.onToggleStop,
    this.detail,
    this.placeTitle,
    this.placeSummary,
    this.onStart,
    this.placeTab = 0,
    this.onPlaceTab,
    this.nearCount = 0,
    this.wayCount = 0,
  });

  /// The picked charger's details, shown at the top of the drawer
  /// (no floating card over the map).
  final Widget? detail;

  /// Place mode (a searched place / trip): "Guindy", "32 min · 12 km".
  final String? placeTitle;
  final String? placeSummary;
  final VoidCallback? onStart;

  /// 0 = chargers near the place, 1 = chargers on the way.
  final int placeTab;
  final ValueChanged<int>? onPlaceTab;
  final int nearCount;
  final int wayCount;

  /// Route mode: [items] are the chargers along the route, and each row
  /// can be added as a stop.
  final Set<String>? stopIds;
  final ValueChanged<StationHit>? onToggleStop;
  bool get _route => onToggleStop != null;

  final ScrollController scrollController;
  final HomeData data;
  final List<NearItem> items;
  final bool showSaved;
  final int savedCount;

  /// The rows of the "Saved" view (built by the Charge tab).
  final List<Widget> savedRows;

  /// False until the first station search has a centre point.
  final bool hasOrigin;
  final bool stationsLoading;
  final bool stationsError;

  /// How many public stations are in view (before the list limit).
  final int stationCount;
  final int listLimit;
  final bool originIsMe;
  final String? selectedId;
  final ValueChanged<bool> onModeChanged;
  final VoidCallback onRetry;
  final ValueChanged<Charger> onFocusCharger;
  final ValueChanged<Charger> onOpenCharger;
  final ValueChanged<StationHit> onPickStation;
  final VoidCallback onAdd;

  /// "12 km in · +0.4 km" on the route list. (T1)
  static String _alongLabel(NearItem it) {
    final String along = it.km < 0.5 ? 'At start' : '${fmtKm(it.km)} in';
    final double? off = it.detourKm;
    return off == null || off < 0.1 ? along : '$along · +${fmtKm(off)}';
  }

  /// A filter or the active vehicle is hiding chargers.
  final bool filtered;

  /// How the list is ordered, e.g. "Nearest first". (M5)
  final String? sortLine;

  @override
  Widget build(BuildContext context) {
    final List<Widget> children = [
      const ChargeSheetHandle(),
      const SizedBox(height: 14),
    ];

    if (detail != null) {
      children.addAll([
        detail!,
        const SizedBox(height: 14),
        const Divider(height: 1, color: PbColors.line),
        const SizedBox(height: 14),
      ]);
    }

    final String? place = placeTitle;
    if (place != null) {
      children.add(
        _PlaceHeader(title: place, summary: placeSummary, onStart: onStart),
      );
      children.add(const SizedBox(height: 12));
      children.add(
        Row(
          children: [
            _Tab(
              label: 'Near ${place.length > 16 ? 'there' : place} · $nearCount',
              on: placeTab == 0,
              onTap: () => onPlaceTab?.call(0),
            ),
            const SizedBox(width: 8),
            _Tab(
              label: 'On the way · $wayCount',
              on: placeTab == 1,
              onTap: () => onPlaceTab?.call(1),
            ),
          ],
        ),
      );
      children.add(const SizedBox(height: 10));
    } else {
      children.add(
        SheetModeChips(
          showSaved: showSaved,
          savedCount: savedCount,
          onChanged: onModeChanged,
        ),
      );
      children.add(const SizedBox(height: 14));
    }

    if (showSaved && place == null) {
      children.addAll(savedRows);
    } else if (!hasOrigin || (stationsLoading && items.isEmpty)) {
      children.add(
        const Padding(
          padding: EdgeInsets.only(top: 24),
          child: Column(
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: PbColors.blue,
                ),
              ),
              SizedBox(height: 12),
              Text('Finding chargers near you…', style: PbText.body),
            ],
          ),
        ),
      );
    } else if (stationsError && items.isEmpty) {
      children.addAll([
        const SizedBox(height: 16),
        const Text(
          "Couldn't load nearby chargers",
          textAlign: TextAlign.center,
          style: PbText.cardTitle,
        ),
        const SizedBox(height: 6),
        const Text(
          'Check your connection and try again.',
          textAlign: TextAlign.center,
          style: PbText.body,
        ),
        const SizedBox(height: 20),
        PbButton(
          label: 'Try again',
          icon: LucideIcons.refreshCw,
          gradient: true,
          onPressed: onRetry,
        ),
      ]);
    } else {
      if (place == null) {
        children.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  _route ? 'Along the route' : 'Chargers nearby',
                  style: const TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: PbColors.indigo,
                  ),
                ),
              ),
              if (stationsLoading)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: PbColors.blue,
                  ),
                )
              else
                Text(
                  // Public chargers only, the same count the filter chips
                  // show. (M6)
                  stationCount > listLimit
                      ? 'Nearest $listLimit in view'
                      : '${items.where((i) => i.hit != null).length} in view',
                  style: PbText.bodySmall,
                ),
            ],
          ),
        );
      }
      if (_route) {
        children.add(
          const Text(
            'Within 2 km of the route, in driving order',
            style: PbText.bodySmall,
          ),
        );
      } else if (place == null) {
        final String line = [
          if (sortLine != null) sortLine!,
          if (!originIsMe) 'from the map centre',
        ].join(' · ');
        if (line.isNotEmpty) {
          children.add(
            Text(
              line[0].toUpperCase() + line.substring(1),
              style: PbText.bodySmall,
            ),
          );
        }
      }
      children.add(const SizedBox(height: 8));

      if (items.isEmpty) {
        children.addAll([
          Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: PbColors.yellow,
                shape: BoxShape.circle,
              ),
              child: const Icon(LucideIcons.zap, size: 28, color: Colors.white),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            filtered ? 'No chargers match' : 'No chargers in this area',
            textAlign: TextAlign.center,
            style: PbText.cardTitle,
          ),
          const SizedBox(height: 6),
          Text(
            filtered
                ? 'Zoom out, or change the filters or vehicle at the top.'
                : 'Move or zoom the map, or list your own charger.',
            textAlign: TextAlign.center,
            style: PbText.body,
          ),
          const SizedBox(height: 20),
          if (!filtered) ChargeAddDashed(onTap: onAdd),
        ]);
      } else {
        for (int i = 0; i < items.length; i++) {
          final NearItem it = items[i];
          final Charger? c = it.charger;
          if (c != null) {
            children.add(
              ChargeRowCard(
                name: c.displayName(data.firstName),
                meta: c.locality.isNotEmpty ? c.locality : 'Your charger',
                distance: fmtKm(it.km),
                tag: ChargerStatusBadge(charger: c),
                selected: c.id == selectedId,
                onTap: () => onFocusCharger(c),
                onOpen: () => onOpenCharger(c),
              ),
            );
          } else {
            final StationHit h = it.hit!;
            final Station s = h.station;
            final String specs = [
              if (s.liveStatus != null) s.liveStatus!,
              if (s.price != null) '₹${s.price}/kWh',
              if (s.powerLabel != null) s.powerLabel!,
              if (s.connectors.isNotEmpty) s.connectorsLabel,
              if (s.ports > 0 && !s.isPowerbunk)
                '${s.ports} ${s.ports == 1 ? 'port' : 'ports'}',
            ].join(' · ');
            children.add(
              ChargeRowCard(
                name: s.name,
                meta: specs.isEmpty ? 'Specs not listed' : specs,
                // On the route list, km = how far along the route, so say
                // so, plus the detour; never a bare "0 m". (T1)
                distance: _route ? _alongLabel(it) : fmtKm(it.km),
                tag: s.isPowerbunk
                    ? const ChargeTag('Powerbunk', strong: true)
                    : isUnverifiedStation(s) && specs.isNotEmpty
                    ? const ChargeTag('Unverified')
                    : null,
                trailing: _route
                    ? ChargeStopButton(
                        on: stopIds?.contains(s.id) ?? false,
                        onTap: () => onToggleStop!(h),
                      )
                    : null,
                selected: s.id == selectedId,
                onTap: () => onPickStation(h),
                // Same row style for every charger: a chevron that opens
                // its card (the route list shows "+ Stop" instead). (M9)
                onOpen: _route ? null : () => onPickStation(h),
              ),
            );
          }
          if (i < items.length - 1) {
            children.add(
              const Divider(
                height: 1,
                thickness: 1,
                indent: 12,
                endIndent: 12,
                color: PbColors.line,
              ),
            );
          }
        }
      }
    }

    return Container(
      decoration: const BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PbRadii.sheetTop),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x2614101F),
            blurRadius: 24,
            offset: Offset(0, -6),
          ),
        ],
      ),
      child: ListView(
        controller: scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
        children: children,
      ),
    );
  }
}

/// Place mode header: the place, drive time, and Start.
class _PlaceHeader extends StatelessWidget {
  const _PlaceHeader({required this.title, this.summary, this.onStart});

  final String title;
  final String? summary;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: PbText.family,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: PbColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                summary ?? 'Finding the best route…',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: PbText.bodySmall.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: summary == null ? PbColors.muted : PbColors.ink,
                ),
              ),
            ],
          ),
        ),
        if (onStart != null) ...[
          const SizedBox(width: 10),
          Material(
            color: PbColors.ink,
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onStart,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.navigation,
                      size: 16,
                      color: PbColors.white,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Start',
                      style: TextStyle(
                        fontFamily: PbText.family,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: PbColors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: PbMotion.quick,
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? PbColors.ink : PbColors.backdrop,
            borderRadius: BorderRadius.circular(PbRadii.chip),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: PbText.family,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: on ? PbColors.white : PbColors.ink,
            ),
          ),
        ),
      ),
    );
  }
}
