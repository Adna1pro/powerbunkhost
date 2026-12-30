// lib/features/charge/charge_filters.dart
import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/charge/charge_models.dart';
import 'package:powerbunkhost/features/charge/station_facets.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// Edit these lists to change the options in the trays.
const List<double> kKwOptions = [7, 25, 60, 120];
const List<int> kPriceOptions = [10, 15, 20]; // rupees per kWh

/// Every speed in the Filters screen.
const List<double> kKwAll = [7, 15, 25, 60, 90, 120, 150, 240];
const List<double> kRatingOptions = [3, 4, 4.5];

enum ChargeSort { relevance, nearest, fastest, cheapest, rating, free }

extension ChargeSortX on ChargeSort {
  String get label => switch (this) {
    ChargeSort.relevance => 'Best match',
    ChargeSort.nearest => 'Nearest',
    ChargeSort.fastest => 'Fastest',
    ChargeSort.cheapest => 'Cheapest',
    ChargeSort.rating => 'Top rated',
    ChargeSort.free => 'Most free',
  };
}

const Object _keep = Object();

class ChargeFilters {
  const ChargeFilters({
    this.type,
    this.minKw,
    this.maxPrice,
    this.plugs,
    this.sort = ChargeSort.nearest, // default: nearest first (M5)
    this.freeNow = false,
    this.openNow = false,
    this.verifiedOnly = false,
    this.access = const {},
    this.vehicles = const {},
    this.places = const {},
    this.networks = const {},
    this.minRating,
  });

  final String? type; // 'AC' or 'DC'
  final double? minKw;
  final int? maxPrice;

  /// Plugs of the active vehicle (models/vehicle.dart); null = any plug.
  final List<String>? plugs;

  final ChargeSort sort;

  /// Live: a free port now (Google) or a host taking requests.
  final bool freeNow;

  /// Hides chargers known to be closed now.
  final bool openNow;

  /// Hides chargers without power or plug details.
  final bool verifiedOnly;

  /// Ids from station_facets.dart (kAccessKinds, kVehicleKinds,
  /// kPlaceKinds) and network names ("Tata Power", "Powerbunk").
  final Set<String> access;
  final Set<String> vehicles;
  final Set<String> places;
  final Set<String> networks;

  /// Google rating, e.g. 4 = 4 stars and up.
  final double? minRating;

  bool get active =>
      type != null ||
      minKw != null ||
      maxPrice != null ||
      plugs != null ||
      freeNow ||
      openNow ||
      verifiedOnly ||
      access.isNotEmpty ||
      vehicles.isNotEmpty ||
      places.isNotEmpty ||
      networks.isNotEmpty ||
      minRating != null;

  /// How many groups are set, sort included (the badge on "Filters").
  int get count => [
    type != null,
    minKw != null,
    maxPrice != null,
    plugs != null,
    freeNow,
    openNow,
    verifiedOnly,
    access.isNotEmpty,
    vehicles.isNotEmpty,
    places.isNotEmpty,
    networks.isNotEmpty,
    minRating != null,
    sort != ChargeSort.nearest,
  ].where((b) => b).length;

  /// "Fast · Free now · CCS2" for the search row.
  String get summary => [
    if (type == 'DC') 'Fast' else if (type == 'AC') 'AC',
    if (minKw != null) '${minKw!.round()}+ kW',
    ...?plugs,
    if (freeNow) 'Free now',
    if (openNow) 'Open now',
    if (minRating != null) '${_stars(minRating!)}★+',
    if (maxPrice != null) 'Up to ₹$maxPrice',
    ...networks,
    if (places.isNotEmpty)
      '${places.length} place type${places.length == 1 ? '' : 's'}',
    if (sort != ChargeSort.nearest) sort.label,
  ].join(' · ');

  static String _stars(double r) =>
      r == r.roundToDouble() ? '${r.round()}' : r.toString();

  ChargeFilters copyWith({
    Object? type = _keep,
    Object? minKw = _keep,
    Object? maxPrice = _keep,
    Object? plugs = _keep,
    ChargeSort? sort,
    bool? freeNow,
    bool? openNow,
    bool? verifiedOnly,
    Set<String>? access,
    Set<String>? vehicles,
    Set<String>? places,
    Set<String>? networks,
    Object? minRating = _keep,
  }) => ChargeFilters(
    type: identical(type, _keep) ? this.type : type as String?,
    minKw: identical(minKw, _keep) ? this.minKw : minKw as double?,
    maxPrice: identical(maxPrice, _keep) ? this.maxPrice : maxPrice as int?,
    plugs: identical(plugs, _keep) ? this.plugs : plugs as List<String>?,
    sort: sort ?? this.sort,
    freeNow: freeNow ?? this.freeNow,
    openNow: openNow ?? this.openNow,
    verifiedOnly: verifiedOnly ?? this.verifiedOnly,
    access: access ?? this.access,
    vehicles: vehicles ?? this.vehicles,
    places: places ?? this.places,
    networks: networks ?? this.networks,
    minRating: identical(minRating, _keep)
        ? this.minRating
        : minRating as double?,
  );

  ChargeFilters withType(String? v) => copyWith(type: v);
  ChargeFilters withKw(double? v) => copyWith(minKw: v);
  ChargeFilters withPrice(int? v) => copyWith(maxPrice: v);
  ChargeFilters withPlugs(List<String>? v) => copyWith(plugs: v);

  @override
  bool operator ==(Object other) =>
      other is ChargeFilters &&
      other.type == type &&
      other.minKw == minKw &&
      other.maxPrice == maxPrice &&
      listEquals(other.plugs, plugs) &&
      other.sort == sort &&
      other.freeNow == freeNow &&
      other.openNow == openNow &&
      other.verifiedOnly == verifiedOnly &&
      setEquals(other.access, access) &&
      setEquals(other.vehicles, vehicles) &&
      setEquals(other.places, places) &&
      setEquals(other.networks, networks) &&
      other.minRating == minRating;

  @override
  int get hashCode => Object.hash(
    type,
    minKw,
    maxPrice,
    plugs == null ? null : Object.hashAll(plugs!),
    sort,
    freeNow,
    openNow,
    verifiedOnly,
    Object.hashAllUnordered(access),
    Object.hashAllUnordered(vehicles),
    Object.hashAllUnordered(places),
    Object.hashAllUnordered(networks),
    minRating,
  );

  /// Unknown specs never match while a filter is on.
  bool matchesStation(Station s) {
    if (plugs != null && !s.connectors.any(plugs!.contains)) return false;
    if (type != null) {
      final bool ok = type == 'DC' ? s.hasDc : s.hasAc;
      if (!ok) return false;
    }
    if (minKw != null) {
      final double? k = s.kwMax;
      if (k == null || k <= 0 || k < minKw!) return false;
    }
    if (maxPrice != null) {
      // Only Powerbunk chargers have a price; public stations list none.
      final int? p = s.price;
      if (p == null || p > maxPrice!) return false;
    }
    if (freeNow && !isFreeNow(s)) return false;
    if (openNow && isOpenNow(s) == false) return false;
    if (verifiedOnly && isUnverifiedStation(s)) return false;
    if (access.isNotEmpty && !access.contains(accessOf(s))) return false;
    if (vehicles.isNotEmpty && !vehiclesOf(s).any(vehicles.contains)) {
      return false;
    }
    if (places.isNotEmpty && !placesOf(s).any(places.contains)) return false;
    if (networks.isNotEmpty && !networks.contains(networkOf(s))) return false;
    if (minRating != null && (s.rating ?? 0) < minRating!) return false;
    return true;
  }

  /// The host's own chargers (shown on the map to their owner).
  bool matchesCharger(Charger c) {
    final String? plug = switch (c.kind) {
      ChargerKind.homeSocket || ChargerKind.portable => '3-pin',
      ChargerKind.acCharger => 'Type 2',
      ChargerKind.dcFast => 'CCS2',
      ChargerKind.evCharger => null,
    };
    if (plugs != null) {
      if (plug == null || !plugs!.contains(plug)) return false;
    }
    if (type != null) {
      final String? t = switch (c.kind) {
        ChargerKind.dcFast => 'DC',
        ChargerKind.evCharger => null,
        _ => 'AC',
      };
      if (t != type) return false;
    }
    if (minKw != null) return false; // no power value stored yet
    if (maxPrice != null) {
      final int? p = c.price;
      if (p == null || p > maxPrice!) return false;
    }
    // Live state, places and ratings aren't known for the host's own list.
    if (freeNow || places.isNotEmpty || minRating != null) return false;
    if (access.isNotEmpty && !access.contains('public')) return false;
    if (networks.isNotEmpty && !networks.contains(kPowerbunkNetwork)) {
      return false;
    }
    if (vehicles.isNotEmpty) {
      final Set<String> fits = switch (plug) {
        '3-pin' => {'bike', 'three'},
        null => const {},
        _ => {'car'},
      };
      if (!fits.any(vehicles.contains)) return false;
    }
    return true;
  }
}

/// Puts the list in [sort] order. Relevance = distance, nudged: free or
/// bookable chargers come up, ones with missing details go down.
List<NearItem> sortNear(List<NearItem> items, ChargeSort sort) {
  double rel(NearItem it) {
    final Station? s = it.hit?.station;
    if (s == null) return it.km;
    double f = 1;
    if (isFreeNow(s)) f *= 0.75;
    if (isUnverifiedStation(s)) f *= 1.5;
    if (isOpenNow(s) == false) f *= 1.6;
    return it.km * f;
  }

  // Unknown values go last; ties go to the nearest.
  int by(NearItem a, NearItem b, double? Function(Station s) v, bool desc) {
    final double? x = a.hit == null ? null : v(a.hit!.station);
    final double? y = b.hit == null ? null : v(b.hit!.station);
    if (x == null && y == null) return a.km.compareTo(b.km);
    if (x == null) return 1;
    if (y == null) return -1;
    final int c = desc ? y.compareTo(x) : x.compareTo(y);
    return c != 0 ? c : a.km.compareTo(b.km);
  }

  final List<NearItem> out = [...items];
  switch (sort) {
    case ChargeSort.relevance:
      out.sort((a, b) => rel(a).compareTo(rel(b)));
    case ChargeSort.nearest:
      out.sort((a, b) => a.km.compareTo(b.km));
    case ChargeSort.fastest:
      out.sort((a, b) => by(a, b, (s) => s.kwMax, true));
    case ChargeSort.cheapest:
      out.sort((a, b) => by(a, b, (s) => s.price?.toDouble(), false));
    case ChargeSort.rating:
      out.sort((a, b) => by(a, b, (s) => s.rating, true));
    case ChargeSort.free:
      out.sort(
        (a, b) => by(
          a,
          b,
          (s) => s.freeNow?.toDouble() ?? (isFreeNow(s) ? 1 : null),
          true,
        ),
      );
  }
  return out;
}

/// Shown as an "Unverified" label when NO filter is on.
bool isUnverifiedStation(Station s) =>
    !s.isPowerbunk &&
    (s.kwMax == null || s.kwMax! <= 0 || s.connectors.isEmpty);

enum _Tray { vehicle, power, price }

/// The chips under the search bar. One tap for the common filter (Fast);
/// the others open a small tray right under the chips, so the thumb never
/// travels to the bottom of the screen and back.
class ChargeFilterRow extends StatefulWidget {
  const ChargeFilterRow({
    super.key,
    required this.filters,
    required this.onChanged,
    this.vehicles = const [],
    this.onPickVehicle,
    this.onAddVehicle,
    this.onManageVehicles,
    this.tag,
    this.onClearTag,
    this.onOpenAll,
    this.vehicleKey,
  });

  /// Lets the first-time tips find the vehicle chip.
  final Key? vehicleKey;

  /// Opens the full Filters screen (the first chip, with a count).
  final VoidCallback? onOpenAll;

  /// An operator picked up from the search ("Tata Power"), removable.
  final String? tag;
  final VoidCallback? onClearTag;

  final ChargeFilters filters;
  final ValueChanged<ChargeFilters> onChanged;

  /// The driver's vehicles; the active one filters plugs.
  final List<Vehicle> vehicles;

  /// A vehicle id, or null for "Any vehicle".
  final ValueChanged<String?>? onPickVehicle;

  /// Shows the vehicle chip when set.
  final VoidCallback? onAddVehicle;
  final VoidCallback? onManageVehicles;

  @override
  State<ChargeFilterRow> createState() => _ChargeFilterRowState();
}

class _ChargeFilterRowState extends State<ChargeFilterRow> {
  _Tray? _open;

  ChargeFilters get _f => widget.filters;

  Vehicle? get _active {
    for (final Vehicle v in widget.vehicles) {
      if (v.active) return v;
    }
    return null;
  }

  void _toggle(_Tray t) => setState(() => _open = _open == t ? null : t);

  void _close() {
    if (_open != null) setState(() => _open = null);
  }

  /// Applies a choice and closes the tray.
  void _apply(ChargeFilters f) {
    setState(() => _open = null);
    widget.onChanged(f);
  }

  void _vehicleChip() {
    if (widget.vehicles.isEmpty) {
      _close();
      widget.onAddVehicle?.call();
    } else {
      _toggle(_Tray.vehicle);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Vehicle? v = _active;
    final bool fast = _f.type == 'DC';
    return TapRegion(
      onTapOutside: (_) => _close(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 2),
              children: [
                if (widget.onOpenAll != null) ...[
                  FiltersCapsule(
                    count: _f.count,
                    onTap: () {
                      _close();
                      widget.onOpenAll!();
                    },
                  ),
                  const SizedBox(width: 8),
                ],
                if (widget.onAddVehicle != null) ...[
                  _Capsule(
                    key: widget.vehicleKey,
                    label:
                        v?.shortName ??
                        (widget.vehicles.isEmpty ? 'My EV' : 'Any EV'),
                    icon: widget.vehicles.isEmpty
                        ? LucideIcons.plus300
                        : LucideIcons.car300,
                    on: v != null,
                    arrow: widget.vehicles.isNotEmpty,
                    open: _open == _Tray.vehicle,
                    onTap: _vehicleChip,
                  ),
                  const SizedBox(width: 8),
                ],
                if (_f.plugs != null) ...[
                  _Capsule(
                    label: _f.plugs!.join(' / '),
                    icon: LucideIcons.x300,
                    on: true,
                    onTap: () => _apply(_f.withPlugs(null)),
                  ),
                  const SizedBox(width: 8),
                ],
                if (widget.tag != null) ...[
                  _Capsule(
                    label: widget.tag!,
                    icon: LucideIcons.x300,
                    on: true,
                    onTap: () => widget.onClearTag?.call(),
                  ),
                  const SizedBox(width: 8),
                ],
                if (_f.sort != ChargeSort.nearest) ...[
                  _Capsule(
                    label: _f.sort.label,
                    icon: LucideIcons.x300,
                    on: true,
                    onTap: () => _apply(_f.copyWith(sort: ChargeSort.nearest)),
                  ),
                  const SizedBox(width: 8),
                ],
                _Capsule(
                  label: 'Fast',
                  icon: LucideIcons.zap300,
                  on: fast,
                  onTap: () => _apply(_f.withType(fast ? null : 'DC')),
                ),
                const SizedBox(width: 8),
                _Capsule(
                  label: 'Free now',
                  icon: LucideIcons.circleCheck300,
                  on: _f.freeNow,
                  onTap: () => _apply(_f.copyWith(freeNow: !_f.freeNow)),
                ),
                const SizedBox(width: 8),
                _Capsule(
                  label: _f.minKw != null ? '${_f.minKw!.round()}+ kW' : 'kW',
                  on: _f.minKw != null,
                  arrow: true,
                  open: _open == _Tray.power,
                  onTap: () => _toggle(_Tray.power),
                ),
                const SizedBox(width: 8),
                _Capsule(
                  label: _f.maxPrice != null
                      ? 'Up to ₹${_f.maxPrice}'
                      : 'Price',
                  on: _f.maxPrice != null,
                  arrow: true,
                  open: _open == _Tray.price,
                  onTap: () => _toggle(_Tray.price),
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: PbMotion.quick,
            curve: PbMotion.curve,
            alignment: Alignment.topCenter,
            child: _open == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: _TrayCard(child: _tray(_open!, v)),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _tray(_Tray t, Vehicle? active) {
    switch (t) {
      case _Tray.vehicle:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final Vehicle x in widget.vehicles)
                  _Option(
                    label: x.shortName,
                    on: x.active,
                    onTap: () {
                      _close();
                      widget.onPickVehicle?.call(x.id);
                    },
                  ),
                _Option(
                  label: 'Any vehicle',
                  on: active == null,
                  onTap: () {
                    _close();
                    widget.onPickVehicle?.call(null);
                  },
                ),
                _Option(
                  label: 'Add',
                  icon: LucideIcons.plus300,
                  on: false,
                  onTap: () {
                    _close();
                    widget.onAddVehicle?.call();
                  },
                ),
              ],
            ),
            _TrayFoot(
              text: active == null
                  ? 'Showing every plug.'
                  : 'Showing plugs that fit: ${active.plugsLabel}.',
              action: 'Manage',
              onAction: () {
                _close();
                widget.onManageVehicles?.call();
              },
            ),
          ],
        );
      case _Tray.power:
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Option(
              label: 'Any',
              on: _f.minKw == null,
              onTap: () => _apply(_f.withKw(null)),
            ),
            for (final double k in kKwOptions)
              _Option(
                label: '${k.round()}+ kW',
                on: _f.minKw == k,
                onTap: () => _apply(_f.withKw(k)),
              ),
          ],
        );
      case _Tray.price:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Option(
                  label: 'Any',
                  on: _f.maxPrice == null,
                  onTap: () => _apply(_f.withPrice(null)),
                ),
                for (final int p in kPriceOptions)
                  _Option(
                    label: '₹$p',
                    on: _f.maxPrice == p,
                    onTap: () => _apply(_f.withPrice(p)),
                  ),
              ],
            ),
            const _TrayFoot(
              text:
                  'Max price per kWh. Public stations don\'t list prices, so only '
                  'Powerbunk chargers show.',
            ),
          ],
        );
    }
  }
}

/// "Filters" with a count of what is set. Opens the full screen.
class FiltersCapsule extends StatelessWidget {
  const FiltersCapsule({
    super.key,
    required this.count,
    required this.onTap,
    this.flat = false,
  });

  final int count;
  final VoidCallback onTap;

  /// No shadow (inside the search dropdown).
  final bool flat;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: count == 0 ? 'All filters' : 'All filters, $count on',
      child: PbPressable(
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
          decoration: BoxDecoration(
            color: PbColors.white,
            borderRadius: BorderRadius.circular(PbRadii.chip),
            border: Border.all(
              color: count > 0 ? PbColors.brand : PbColors.line,
              width: count > 0 ? 1.5 : 1,
            ),
            boxShadow: flat
                ? null
                : const [
                    BoxShadow(
                      color: Color(0x1A0A0A0A),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                      spreadRadius: -3,
                    ),
                  ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.slidersHorizontal300,
                size: 16,
                color: PbColors.ink,
              ),
              const SizedBox(width: 6),
              Text(
                'Filters',
                style: TextStyle(
                  fontFamily: PbText.family,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: PbColors.ink,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  constraints: const BoxConstraints(minWidth: 18),
                  height: 18,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: PbColors.brand,
                    borderRadius: const BorderRadius.all(Radius.circular(9)),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: PbColors.onBrand,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Filter while you search: one-tap toggles at the top of the search
/// dropdown. They apply to what the search shows next.
class ChargeQuickFilters extends StatelessWidget {
  const ChargeQuickFilters({
    super.key,
    required this.filters,
    required this.onChanged,
    required this.onOpenAll,
  });

  final ChargeFilters filters;
  final ValueChanged<ChargeFilters> onChanged;
  final VoidCallback onOpenAll;

  @override
  Widget build(BuildContext context) {
    final ChargeFilters f = filters;
    final bool fast = f.type == 'DC';
    final bool top = f.minRating != null;
    final bool pb = f.networks.contains(kPowerbunkNetwork);
    Widget chip(String label, IconData icon, bool on, ChargeFilters next) =>
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: _Capsule(
            label: label,
            icon: icon,
            on: on,
            flat: true,
            onTap: () => onChanged(next),
          ),
        );
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: [
          FiltersCapsule(count: f.count, onTap: onOpenAll, flat: true),
          chip('Fast', LucideIcons.zap300, fast, f.withType(fast ? null : 'DC')),
          chip(
            'Free now',
            LucideIcons.circleCheck300,
            f.freeNow,
            f.copyWith(freeNow: !f.freeNow),
          ),
          chip(
            'Open now',
            LucideIcons.clock300,
            f.openNow,
            f.copyWith(openNow: !f.openNow),
          ),
          chip(
            'Top rated',
            LucideIcons.star300,
            top,
            f.copyWith(
              minRating: top ? null : 4.0,
              sort: top ? ChargeSort.nearest : ChargeSort.rating,
            ),
          ),
          chip(
            'Powerbunk',
            LucideIcons.plugZap300,
            pb,
            f.copyWith(
              networks: pb
                  ? (f.networks.toSet()..remove(kPowerbunkNetwork))
                  : {...f.networks, kPowerbunkNetwork},
            ),
          ),
        ],
      ),
    );
  }
}

class _TrayCard extends StatelessWidget {
  const _TrayCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x290A0A0A),
            blurRadius: 18,
            offset: Offset(0, 6),
            spreadRadius: -4,
          ),
        ],
      ),
      child: child,
    );
  }
}

class _TrayFoot extends StatelessWidget {
  const _TrayFoot({required this.text, this.action, this.onAction});

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 0, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(text, style: PbText.bodySmall.copyWith(fontSize: 13)),
          ),
          if (action != null)
            PbPressable(
              onTap: onAction,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                child: Text(
                  action!,
                  style: PbText.chip.copyWith(
                    fontSize: 13.5,
                    color: PbColors.ink,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A choice inside a tray.
class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.on,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      child: PbPressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: PbMotion.quick,
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: on ? PbColors.brand : PbColors.backdrop,
            borderRadius: BorderRadius.circular(PbRadii.chip),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: on ? PbColors.onBrand : PbColors.ink),
                const SizedBox(width: 6),
              ] else if (on) ...[
                Icon(LucideIcons.check300, size: 16, color: PbColors.onBrand),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontFamily: PbText.family,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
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

/// A chip in the row. [arrow] = opens a tray; it turns while [open].
class _Capsule extends StatelessWidget {
  const _Capsule({
    super.key,
    required this.label,
    required this.on,
    required this.onTap,
    this.icon,
    this.arrow = false,
    this.open = false,
    this.flat = false,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;
  final IconData? icon;
  final bool arrow;
  final bool open;
  final bool flat;

  @override
  Widget build(BuildContext context) {
    final Color fg = on ? PbColors.onBrand : PbColors.ink;
    return Semantics(
      button: true,
      selected: on,
      child: PbPressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: PbMotion.quick,
          alignment: Alignment.center,
          padding: EdgeInsets.fromLTRB(
            icon != null ? 12 : 16,
            0,
            arrow ? 10 : 16,
            0,
          ),
          decoration: BoxDecoration(
            color: on ? PbColors.brand : PbColors.white,
            borderRadius: BorderRadius.circular(PbRadii.chip),
            border: Border.all(
              color: on || open ? PbColors.brand : PbColors.line,
              width: open && !on ? 1.5 : 1,
            ),
            boxShadow: flat
                ? null
                : const [
                    BoxShadow(
                      color: Color(0x1A0A0A0A),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                      spreadRadius: -3,
                    ),
                  ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: fg),
                const SizedBox(width: 6),
              ],
              // Long vehicle names get cut, so all four chips fit a phone.
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ),
              if (arrow) ...[
                const SizedBox(width: 4),
                AnimatedRotation(
                  turns: open ? 0.5 : 0,
                  duration: PbMotion.quick,
                  child: Icon(LucideIcons.chevronDown300, size: 15, color: fg),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
