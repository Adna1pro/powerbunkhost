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
import 'package:powerbunkhost/widgets/pb_motion.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';
import 'package:powerbunkhost/widgets/pb_slide_tabs.dart';
import 'package:powerbunkhost/widgets/pb_tap_card.dart';
import 'package:powerbunkhost/widgets/saved_widgets.dart';

/// The "Chargers nearby" list inside the drawer: Saved toggle, loading / error / empty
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
    final List<Widget> children = [];

    if (detail != null) {
      children.addAll([
        detail!,
        const SizedBox(height: 14),
        Divider(height: 1, color: PbColors.line),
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
        PbSlideTabs(
          index: placeTab,
          onChanged: (i) => onPlaceTab?.call(i),
          tabs: [
            PbSlideTab(
              'Near ${place.length > 10 ? 'there' : place}',
              count: nearCount,
            ),
            PbSlideTab('On the way', count: wayCount),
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
      for (int i = 0; i < savedRows.length; i++) {
        children.add(
          PbRise(key: ValueKey('saved_$i'), index: i, child: savedRows[i]),
        );
      }
    } else if (!hasOrigin || (stationsLoading && items.isEmpty)) {
      children.addAll([
        Text(
          'Finding chargers…',
          style: TextStyle(
            fontFamily: PbText.family,
            fontSize: 21,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
            color: PbColors.ink,
          ),
        ),
        const SizedBox(height: 12),
        const PbSkeletonRows(),
      ]);
    } else if (stationsError && items.isEmpty) {
      children.addAll([
        const SizedBox(height: 16),
        Text(
          "Couldn't load nearby chargers",
          textAlign: TextAlign.center,
          style: PbText.cardTitle,
        ),
        const SizedBox(height: 6),
        Text(
          'Check your connection and try again.',
          textAlign: TextAlign.center,
          style: PbText.body,
        ),
        const SizedBox(height: 20),
        PbButton(
          label: 'Try again',
          icon: LucideIcons.refreshCw300,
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
                  style: TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 21,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.5,
                    color: PbColors.indigo,
                  ),
                ),
              ),
              if (stationsLoading)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: PbColors.blue,
                  ),
                )
              else
                Text(
                  countLabel(items, stationCount, listLimit),
                  style: PbText.bodySmall.copyWith(fontSize: 13),
                ),
            ],
          ),
        );
      }
      if (_route) {
        children.add(
          Text(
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
          const Center(
            child: PbIconTile(LucideIcons.zap300, accent: true, size: 56),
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
        final Set<String> seen = {};
        void row(int i, String id, Widget card) => children.add(
          PbRise(
            // One key per charger, so a row keeps its place (and doesn't rise
            // again) when the list is refreshed.
            key: ValueKey(
              '${_route ? 'route' : 'near'}_$id${seen.add(id) ? '' : '_$i'}',
            ),
            index: i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: card,
            ),
          ),
        );
        for (int i = 0; i < items.length; i++) {
          final NearItem it = items[i];
          final Charger? c = it.charger;
          if (c != null) {
            row(
              i,
              c.id,
              ChargeRowCard(
                icon: LucideIcons.housePlug300,
                accent: true,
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
            final String? live = s.liveStatus;
            // Only what fits on one line: two specs, or one after
            // "1 of 2 free". The rest is on the charger's card.
            final String specs = [
              if (s.price != null) '₹${s.price}/kWh',
              if (s.powerLabel != null) s.powerLabel!,
              if (s.connectors.isNotEmpty) s.connectorsLabel,
              if (s.ports > 0 && !s.isPowerbunk)
                '${s.ports} ${s.ports == 1 ? 'port' : 'ports'}',
            ].take(live == null ? 2 : 1).join(' · ');
            row(
              i,
              s.id,
              ChargeRowCard(
                name: s.name,
                meta: specs.isEmpty ? 'Specs not listed' : specs,
                // On the route list, km = how far along the route, so say
                // so, plus the detour; never a bare "0 m". (T1)
                distance: _route ? _alongLabel(it) : fmtKm(it.km),
                tag: live == null
                    ? null
                    : ChargeLiveBadge(text: live, free: s.isFreeNow),
                icon: s.isPowerbunk
                    ? LucideIcons.housePlug300
                    : LucideIcons.zap300,
                accent: s.isPowerbunk,
                nameTag: isUnverifiedStation(s) && specs.isNotEmpty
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
                // The route list shows "+ Stop" instead of the arrow. (M9)
                arrow: !_route,
              ),
            );
          }
        }
      }
    }

    return ListView(
      controller: scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      // Room at the end for the floating "Map" button.
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
      children: children,
    );
  }

  /// How many public chargers the list shows; the same count the filter
  /// chips show. (M6)
  static String countLabel(List<NearItem> items, int stations, int limit) =>
      stations > limit
      ? 'Nearest $limit in view'
      : '${items.where((i) => i.hit != null).length} in view';
}

/// What the closed drawer shows on the map: one line to pull or tap, or
/// the trip with its Start button.
class ChargeSheetPeek extends StatelessWidget {
  const ChargeSheetPeek({
    super.key,
    required this.subtitle,
    this.placeTitle,
    this.placeSummary,
    this.onStart,
  });

  /// "20 in view", "Finding chargers…"
  final String subtitle;
  final String? placeTitle;
  final String? placeSummary;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    final String? place = placeTitle;
    return Row(
      children: [
        Expanded(
          child: place != null
              ? _PlaceHeader(
                  title: place,
                  summary: placeSummary,
                  onStart: onStart,
                  compact: true,
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Chargers nearby',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PbText.cardTitle.copyWith(fontSize: 17),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PbText.bodySmall.copyWith(fontSize: 13),
                    ),
                  ],
                ),
        ),
        if (place == null)
          Icon(LucideIcons.chevronUp300, size: 20, color: PbColors.muted),
      ],
    );
  }
}

/// Place mode header: the place, drive time, and Start.
class _PlaceHeader extends StatelessWidget {
  const _PlaceHeader({
    required this.title,
    this.summary,
    this.onStart,
    this.compact = false,
  });

  final String title;
  final String? summary;
  final VoidCallback? onStart;

  /// One line each, for the closed drawer.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: PbText.family,
                  fontSize: compact ? 17 : 21,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.5,
                  color: PbColors.ink,
                ),
              ),
              SizedBox(height: compact ? 0 : 2),
              Text(
                summary ?? 'Finding the best route…',
                maxLines: compact ? 1 : 2,
                overflow: TextOverflow.ellipsis,
                style: PbText.bodySmall.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: summary == null ? PbColors.muted : PbColors.ink,
                ),
              ),
            ],
          ),
        ),
        if (onStart != null) ...[
          const SizedBox(width: 10),
          Semantics(
            button: true,
            child: PbPressable(
              onTap: onStart,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: PbColors.brand,
                  borderRadius: BorderRadius.circular(PbRadii.chip),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.navigation300,
                      size: 16,
                      color: PbColors.onBrand,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Start',
                      style: TextStyle(
                        fontFamily: PbText.family,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: PbColors.onBrand,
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
