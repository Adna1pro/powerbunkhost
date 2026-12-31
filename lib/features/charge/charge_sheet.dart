import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/charge/charge_drawer.dart';
import 'package:powerbunkhost/features/charge/charge_models.dart';
import 'package:powerbunkhost/features/charge/charge_widgets.dart';
import 'package:powerbunkhost/features/charge/route_cards.dart';
import 'package:powerbunkhost/features/charge/trip_logic.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/features/charge/charge_filters.dart';
import 'package:powerbunkhost/models/home_data.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/widgets/charger_status_badge.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_motion.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';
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
    required this.count,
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
    this.wayCount = 0,
    this.wayNote,
  });

  /// The picked charger's details, shown at the top of the drawer
  /// (no floating card over the map).
  final Widget? detail;

  /// Trip mode: the first [wayCount] of [items] are on the way, in driving
  /// order, and can be added as a stop. The rest are at the destination.
  final int wayCount;

  /// Why nothing is listed on the way, e.g. "Finding route…".
  final String? wayNote;
  final Set<String>? stopIds;
  final ValueChanged<StationHit>? onToggleStop;
  bool get _trip => onToggleStop != null;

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

  /// "20 in view", or "Closest is 12 km away" when none are.
  final String count;
  final bool originIsMe;
  final String? selectedId;
  final ValueChanged<bool> onModeChanged;
  final VoidCallback onRetry;
  final ValueChanged<Charger> onFocusCharger;
  final ValueChanged<Charger> onOpenCharger;
  final ValueChanged<StationHit> onPickStation;
  final VoidCallback onAdd;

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

    if (!_trip) {
      children.add(
        SheetModeChips(
          showSaved: showSaved,
          savedCount: savedCount,
          onChanged: onModeChanged,
        ),
      );
      children.add(const SizedBox(height: 14));
    }

    if (showSaved && !_trip) {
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
      if (!_trip) {
        children.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  'Chargers nearby',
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
                Text(count, style: PbText.bodySmall.copyWith(fontSize: 13)),
            ],
          ),
        );
      }
      if (!_trip) {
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
      if (!_trip) children.add(const SizedBox(height: 8));

      if (items.isEmpty) {
        children.addAll([
          const Center(
            child: PbIconTile(LucideIcons.zap300, accent: true, size: 56),
          ),
          const SizedBox(height: 14),
          Text(
            filtered ? 'No chargers match' : 'No chargers to show',
            textAlign: TextAlign.center,
            style: PbText.cardTitle,
          ),
          const SizedBox(height: 6),
          Text(
            filtered
                ? 'Change the filters or vehicle at the top.'
                : 'Try again in a moment, or list your own charger.',
            textAlign: TextAlign.center,
            style: PbText.body,
          ),
          const SizedBox(height: 20),
          if (!filtered && !_trip) ChargeAddDashed(onTap: onAdd),
        ]);
      } else {
        final Set<String> seen = {};
        void row(int i, String id, Widget card) => children.add(
          PbRise(
            // One key per charger, so a row keeps its place (and doesn't rise
            // again) when the list is refreshed.
            key: ValueKey(
              '${_trip ? 'route' : 'near'}_$id${seen.add(id) ? '' : '_$i'}',
            ),
            index: i,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: card,
            ),
          ),
        );
        if (_trip) {
          children.add(
            _GroupTitle(
              'On the way',
              wayCount > 0 ? '$wayCount' : wayNote ?? 'None on this route',
            ),
          );
        }
        for (int i = 0; i < items.length; i++) {
          final bool way = _trip && i < wayCount;
          if (_trip && i == wayCount) {
            children.add(
              _GroupTitle('At destination', '${items.length - wayCount}'),
            );
          }
          final NearItem it = items[i];
          row(
            i,
            it.charger?.id ?? it.hit!.station.id,
            ChargeNearCard(
              item: it,
              firstName: data.firstName,
              selectedId: selectedId,
              onFocusCharger: onFocusCharger,
              onOpenCharger: onOpenCharger,
              onPickStation: onPickStation,
              onTheWay: way,
              isStop: way && (stopIds?.contains(it.hit?.station.id) ?? false),
              onToggleStop: way ? onToggleStop : null,
            ),
          );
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

/// One charger of the list: the host's own, or a station.
class ChargeNearCard extends StatelessWidget {
  const ChargeNearCard({
    super.key,
    required this.item,
    required this.firstName,
    required this.selectedId,
    required this.onFocusCharger,
    required this.onOpenCharger,
    required this.onPickStation,
    this.onTheWay = false,
    this.isStop = false,
    this.onToggleStop,
  });

  final NearItem item;
  final String firstName;
  final String? selectedId;
  final ValueChanged<Charger> onFocusCharger;
  final ValueChanged<Charger> onOpenCharger;
  final ValueChanged<StationHit> onPickStation;

  /// On the route list: the distance is along the route, and the card has
  /// "+ Stop" instead of the arrow. (M9)
  final bool onTheWay;
  final bool isStop;
  final ValueChanged<StationHit>? onToggleStop;

  /// "12 km in · +0.4 km" on the route list. (T1)
  static String _alongLabel(NearItem it) {
    final String along = it.km < 0.5 ? 'At start' : '${fmtKm(it.km)} in';
    final double? off = it.detourKm;
    return off == null || off < 0.1 ? along : '$along · +${fmtKm(off)}';
  }

  @override
  Widget build(BuildContext context) {
    final Charger? c = item.charger;
    if (c != null) {
      return ChargeRowCard(
        icon: LucideIcons.housePlug300,
        accent: true,
        name: c.displayName(firstName),
        meta: c.locality.isNotEmpty ? c.locality : 'Your charger',
        distance: fmtKm(item.km),
        tag: ChargerStatusBadge(charger: c),
        selected: c.id == selectedId,
        onTap: () => onFocusCharger(c),
        onOpen: () => onOpenCharger(c),
      );
    }
    final StationHit h = item.hit!;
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
    return ChargeRowCard(
      name: s.name,
      meta: specs.isEmpty ? 'Specs not listed' : specs,
      // On the route list, km = how far along the route, so say
      // so, plus the detour; never a bare "0 m". (T1)
      distance: onTheWay ? _alongLabel(item) : fmtKm(item.km),
      tag: live == null ? null : ChargeLiveBadge(text: live, free: s.isFreeNow),
      icon: s.isPowerbunk ? LucideIcons.housePlug300 : LucideIcons.zap300,
      accent: s.isPowerbunk,
      nameTag: isUnverifiedStation(s) && specs.isNotEmpty
          ? const ChargeTag('Unverified')
          : null,
      trailing: onTheWay
          ? ChargeStopButton(on: isStop, onTap: () => onToggleStop!(h))
          : null,
      selected: s.id == selectedId,
      onTap: () => onPickStation(h),
      arrow: !onTheWay,
    );
  }
}

/// The start of the list, in the closed drawer on the map: the first
/// charger, and the top of the second one.
class ChargeNearPreview extends StatelessWidget {
  const ChargeNearPreview({
    super.key,
    required this.loading,
    required this.cards,
    required this.emptyText,
  });

  final bool loading;

  /// The first chargers of the list; two are enough.
  final List<Widget> cards;

  /// Shown when there are none.
  final String emptyText;

  static const double _gap = 8;
  static const double _next = 26;

  /// How high it is on a map of [mapHeight]: less on a small screen, and
  /// nothing when the map would get too small (a phone on its side, or the
  /// keyboard is open).
  static double height(BuildContext context, double mapHeight) {
    final double card = 26 + MediaQuery.textScalerOf(context).scale(44);
    final double bar = ChargeDrawer.closedHeight(context);
    for (final double h in [card + _gap + _next, card + _gap]) {
      if (bar + h <= mapHeight * 0.34) return h;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) => ClipRect(
    // Cut off at the bottom of the screen; it never scrolls by itself.
    child: SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: loading
          ? const PbSkeletonRows(count: 2)
          : cards.isEmpty
          ? Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
              child: Text(emptyText, style: PbText.body),
            )
          : Column(
              children: [
                for (final Widget c in cards)
                  Padding(
                    padding: const EdgeInsets.only(bottom: _gap),
                    child: c,
                  ),
              ],
            ),
    ),
  );
}

/// What the closed drawer shows on the map: one line to pull or tap, or
/// the trip with its Start button.
class ChargeSheetPeek extends StatelessWidget {
  const ChargeSheetPeek({
    super.key,
    required this.subtitle,
    this.title = 'Chargers nearby',
    this.action = 'See all',
    this.eta,
    this.onStart,
    this.routes,
  });

  /// "20 in view", "Finding chargers…"
  final String subtitle;
  final String title;

  /// The words beside the arrow.
  final String action;

  /// Set during a trip.
  final TripEta? eta;
  final VoidCallback? onStart;

  /// The routes to choose from, when there is more than one.
  final RouteCards? routes;

  @override
  Widget build(BuildContext context) {
    final RouteCards? cards = routes;
    if (cards == null) return _line();
    return Column(
      children: [
        cards,
        Expanded(child: _line()),
      ],
    );
  }

  Widget _line() {
    final TripEta? trip = eta;
    return Row(
      children: [
        Expanded(
          child: trip != null
              ? _TripHeader(eta: trip, onStart: onStart)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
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
        if (trip == null) ...[
          const SizedBox(width: 10),
          Text(action, style: PbText.chip.copyWith(fontSize: 14)),
          const SizedBox(width: 4),
          Icon(LucideIcons.chevronUp300, size: 20, color: PbColors.ink),
        ],
      ],
    );
  }
}

/// "On the way  4": the title of a group in the trip list.
class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.title, this.count);

  final String title;
  final String count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 10, 2, 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(title, style: PbText.cardTitle.copyWith(fontSize: 17)),
        ),
        const SizedBox(width: 10),
        Text(count, style: PbText.bodySmall.copyWith(fontSize: 13)),
      ],
    ),
  );
}

/// Trip header: how long, when you arrive, and Start.
class _TripHeader extends StatelessWidget {
  const _TripHeader({required this.eta, this.onStart});

  final TripEta eta;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    final String? detail = eta.detail;
    return Row(
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Shrinks with large text, so AM or PM is never cut off.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  eta.title,
                  maxLines: 1,
                  style: TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 20,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.5,
                    color: detail == null ? PbColors.muted : PbColors.ink,
                  ),
                ),
              ),
              if (detail != null)
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PbText.bodySmall.copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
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
