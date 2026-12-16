// lib/features/charge/filters_sheet.dart
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/charge/charge_filters.dart';
import 'package:powerbunkhost/features/charge/station_facets.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/models/vehicle.dart';

/// All filters on one scrolling page. Faster than a menu of categories:
///  - one-tap smart picks at the top ("Fast & free now"), each with a count,
///  - a jump bar that follows the scroll, so every group is one tap away,
///  - every option shows how many chargers around have it, and empty
///    options fade, so nobody taps into a dead end,
///  - the button says how many chargers will show before you apply.
/// Returns the new filters, or null when closed without applying.
Future<ChargeFilters?> showFiltersSheet(
  BuildContext context, {
  required ChargeFilters initial,
  required List<Station> pool,
  Vehicle? vehicle,
}) {
  return showModalBottomSheet<ChargeFilters>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x660A0A0A),
    builder: (_) =>
        FiltersSheet(initial: initial, pool: pool, vehicle: vehicle),
  );
}

class FiltersSheet extends StatefulWidget {
  const FiltersSheet({
    super.key,
    required this.initial,
    required this.pool,
    this.vehicle,
  });

  final ChargeFilters initial;

  /// The chargers around (before filters): counts are worked out from it.
  final List<Station> pool;
  final Vehicle? vehicle;

  @override
  State<FiltersSheet> createState() => _FiltersSheetState();
}

class _Preset {
  const _Preset(this.label, this.icon, this.isOn, this.on, this.off);

  final String label;
  final IconData icon;
  final bool Function(ChargeFilters f) isOn;
  final ChargeFilters Function(ChargeFilters f) on;
  final ChargeFilters Function(ChargeFilters f) off;
}

final List<_Preset> _presets = [
  _Preset(
    'Fast & free now',
    LucideIcons.zap,
    (f) => f.type == 'DC' && f.freeNow,
    (f) => f.copyWith(type: 'DC', freeNow: true),
    (f) => f.copyWith(type: null, freeNow: false),
  ),
  _Preset(
    'Open now',
    LucideIcons.clock,
    (f) => f.openNow,
    (f) => f.copyWith(openNow: true),
    (f) => f.copyWith(openNow: false),
  ),
  _Preset(
    'Top rated',
    LucideIcons.star,
    (f) => f.minRating != null && f.sort == ChargeSort.rating,
    (f) => f.copyWith(minRating: 4.0, sort: ChargeSort.rating),
    (f) => f.copyWith(minRating: null, sort: ChargeSort.relevance),
  ),
  _Preset(
    'Shop & dine',
    LucideIcons.coffee,
    (f) => f.places.containsAll(const {'mall', 'food'}),
    (f) => f.copyWith(places: {...f.places, 'mall', 'food'}),
    (f) =>
        f.copyWith(places: f.places.toSet()..removeAll(const {'mall', 'food'})),
  ),
  _Preset(
    'Powerbunk hosts',
    LucideIcons.plugZap,
    (f) => f.networks.contains(kPowerbunkNetwork),
    (f) => f.copyWith(networks: {...f.networks, kPowerbunkNetwork}),
    (f) => f.copyWith(networks: f.networks.toSet()..remove(kPowerbunkNetwork)),
  ),
  _Preset(
    'Cheapest',
    LucideIcons.indianRupee,
    (f) => f.sort == ChargeSort.cheapest,
    (f) => f.copyWith(sort: ChargeSort.cheapest),
    (f) => f.copyWith(sort: ChargeSort.relevance),
  ),
];

const List<String> _tabs = [
  'Sort',
  'Plug',
  'Speed',
  'Live',
  'Access',
  'Vehicle',
  'Place',
  'Network',
  'Rating',
  'Price',
];

class _FiltersSheetState extends State<FiltersSheet> {
  late ChargeFilters _f = widget.initial;
  final ScrollController _sc = ScrollController();
  final GlobalKey _viewKey = GlobalKey();
  final List<GlobalKey> _keys = List.generate(_tabs.length, (_) => GlobalKey());
  final List<GlobalKey> _tabKeys = List.generate(
    _tabs.length,
    (_) => GlobalKey(),
  );
  int _at = 0;
  bool _jumping = false;
  bool _allNetworks = false;

  // Counts around, worked out once.
  final Map<String, int> _plugN = {};
  final Map<double, int> _kwN = {};
  final Map<String, int> _accessN = {};
  final Map<String, int> _vehicleN = {};
  final Map<String, int> _placeN = {};
  final Map<String, int> _netN = {};
  final Map<double, int> _ratingN = {};
  final Map<int, int> _priceN = {};
  int _freeN = 0, _closedN = 0, _unverifiedN = 0, _acN = 0, _dcN = 0;

  @override
  void initState() {
    super.initState();
    final DateTime now = DateTime.now();
    void add<K>(Map<K, int> m, K k) => m[k] = (m[k] ?? 0) + 1;
    for (final Station s in widget.pool) {
      for (final String p in s.connectors) {
        add(_plugN, p);
      }
      if (s.hasAc) _acN++;
      if (s.hasDc) _dcN++;
      for (final double k in kKwAll) {
        if ((s.kwMax ?? 0) >= k) add(_kwN, k);
      }
      add(_accessN, accessOf(s));
      vehiclesOf(s).forEach((v) => add(_vehicleN, v));
      placesOf(s).forEach((p) => add(_placeN, p));
      final String? n = networkOf(s);
      if (n != null) add(_netN, n);
      for (final double r in kRatingOptions) {
        if ((s.rating ?? 0) >= r) add(_ratingN, r);
      }
      for (final int p in kPriceOptions) {
        if (s.price != null && s.price! <= p) add(_priceN, p);
      }
      if (isFreeNow(s, now)) _freeN++;
      if (isOpenNow(s, now) == false) _closedN++;
      if (isUnverifiedStation(s)) _unverifiedN++;
    }
    _sc.addListener(_onScroll);
  }

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  // ---------- logic ----------

  /// The vehicle's plugs apply while no plug is picked by hand.
  ChargeFilters _eff(ChargeFilters f) =>
      f.plugs != null || widget.vehicle == null
      ? f
      : f.withPlugs(widget.vehicle!.plugs);

  int _matches(ChargeFilters f) {
    final ChargeFilters e = _eff(f);
    if (!e.active) return widget.pool.length;
    int n = 0;
    for (final Station s in widget.pool) {
      if (e.matchesStation(s)) n++;
    }
    return n;
  }

  void _set(ChargeFilters f) => setState(() => _f = f);

  Set<String> _toggle(Set<String> s, String v) =>
      s.contains(v) ? (s.toSet()..remove(v)) : {...s, v};

  bool _sectionOn(int i) => switch (i) {
    0 => _f.sort != ChargeSort.relevance,
    1 => _f.plugs != null,
    2 => _f.type != null || _f.minKw != null,
    3 => _f.freeNow || _f.openNow || _f.verifiedOnly,
    4 => _f.access.isNotEmpty,
    5 => _f.vehicles.isNotEmpty,
    6 => _f.places.isNotEmpty,
    7 => _f.networks.isNotEmpty,
    8 => _f.minRating != null,
    _ => _f.maxPrice != null,
  };

  // ---------- jump bar ----------

  double? _topOf(GlobalKey k) {
    final RenderBox? box = k.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return null;
    return box.localToGlobal(Offset.zero).dy;
  }

  void _onScroll() {
    if (_jumping) return;
    final double? top = _topOf(_viewKey);
    if (top == null) return;
    int at = 0;
    for (int i = 0; i < _keys.length; i++) {
      final double? y = _topOf(_keys[i]);
      if (y != null && y - top <= 48) at = i;
    }
    // At the very bottom the last group is the current one.
    if (_sc.position.pixels >= _sc.position.maxScrollExtent - 4) {
      at = _keys.length - 1;
    }
    if (at != _at) {
      setState(() => _at = at);
      _showTab(at);
    }
  }

  void _showTab(int i) {
    final BuildContext? c = _tabKeys[i].currentContext;
    if (c != null) {
      Scrollable.ensureVisible(
        c,
        alignment: 0.5,
        duration: PbMotion.quick,
        curve: PbMotion.curve,
      );
    }
  }

  Future<void> _jump(int i) async {
    final BuildContext? c = _keys[i].currentContext;
    if (c == null) return;
    setState(() {
      _at = i;
      _jumping = true;
    });
    _showTab(i);
    await Scrollable.ensureVisible(
      c,
      duration: PbMotion.card,
      curve: PbMotion.curve,
    );
    _jumping = false;
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    final double h = MediaQuery.sizeOf(context).height;
    final double bottom = MediaQuery.paddingOf(context).bottom;
    final int n = _matches(_f);
    return Container(
      height: h * 0.92,
      decoration: const BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: PbColors.line,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Filters',
                        style: TextStyle(
                          fontFamily: PbText.family,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: PbColors.ink,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.pool.isEmpty
                            ? 'Move the map to find chargers'
                            : '$n of ${widget.pool.length} chargers around match',
                        style: PbText.bodySmall.copyWith(fontSize: 13),
                      ),
                    ],
                  ),
                ),
                if (_f.count > 0)
                  _TextLink('Reset', () => _set(const ChargeFilters())),
                const SizedBox(width: 4),
                _RoundIcon(
                  icon: LucideIcons.x,
                  label: 'Close',
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: _presets.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final _Preset p = _presets[i];
                final bool on = p.isOn(_f);
                return _PresetChip(
                  label: p.label,
                  icon: p.icon,
                  on: on,
                  count: on ? null : _matches(p.on(_f)),
                  onTap: () => _set(on ? p.off(_f) : p.on(_f)),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Container(
            height: 42,
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: PbColors.line)),
            ),
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: _tabs.length,
              itemBuilder: (_, i) => _JumpTab(
                key: _tabKeys[i],
                label: _tabs[i],
                current: _at == i,
                dot: _sectionOn(i),
                onTap: () => _jump(i),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              key: _viewKey,
              controller: _sc,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _sortSection(),
                  _plugSection(),
                  _speedSection(),
                  _liveSection(),
                  _accessSection(),
                  _vehicleSection(),
                  _placeSection(),
                  _networkSection(),
                  _ratingSection(),
                  _priceSection(),
                ],
              ),
            ),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + bottom),
            decoration: const BoxDecoration(
              color: PbColors.white,
              border: Border(top: BorderSide(color: PbColors.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _Pill(
                    label: 'Clear all',
                    dark: false,
                    onTap: _f.count == 0
                        ? null
                        : () => _set(const ChargeFilters()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: _Pill(
                    label: n == 1 ? 'Show 1 charger' : 'Show $n chargers',
                    dark: true,
                    onTap: () => Navigator.of(context).pop(_f),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sortSection() => _Section(
    key: _keys[0],
    title: 'Sort by',
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final ChargeSort s in ChargeSort.values)
          _Choice(
            label: s.label,
            on: _f.sort == s,
            onTap: () => _set(_f.copyWith(sort: s)),
          ),
      ],
    ),
  );

  Widget _plugSection() {
    final Vehicle? v = widget.vehicle;
    final List<String> picked = _f.plugs ?? v?.plugs ?? const [];
    final bool viaEv = _f.plugs == null && v != null;
    return _Section(
      key: _keys[1],
      title: 'Plug type',
      note: viaEv
          ? 'Matching your ${v.shortName}. Tap to pick your own.'
          : 'Pick one or more.',
      action: _f.plugs != null ? 'Any plug' : null,
      onAction: () => _set(_f.withPlugs(null)),
      child: _Grid(
        columns: 4,
        children: [
          for (final PlugKind p in kPlugKinds)
            _Tile(
              on: picked.contains(p.id),
              count: _plugN[p.id] ?? 0,
              label: p.label,
              sub: p.sub,
              icon: (c) => PlugGlyph(id: p.id, size: 30, color: c),
              onTap: () {
                final List<String> next = picked.contains(p.id)
                    ? (picked.toList()..remove(p.id))
                    : [...picked, p.id];
                _set(_f.withPlugs(next.isEmpty ? null : next));
              },
            ),
        ],
      ),
    );
  }

  Widget _speedSection() => _Section(
    key: _keys[2],
    title: 'Charger speed',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Choice(
              label: 'AC + DC',
              on: _f.type == null,
              onTap: () => _set(_f.withType(null)),
            ),
            _Choice(
              label: 'AC',
              count: _acN,
              on: _f.type == 'AC',
              onTap: () => _set(_f.withType('AC')),
            ),
            _Choice(
              label: 'DC fast',
              icon: LucideIcons.zap,
              count: _dcN,
              on: _f.type == 'DC',
              onTap: () => _set(_f.withType('DC')),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Choice(
              label: 'Any power',
              on: _f.minKw == null,
              onTap: () => _set(_f.withKw(null)),
            ),
            for (final double k in kKwAll)
              _Choice(
                label: '${k.round()}+ kW',
                count: _kwN[k] ?? 0,
                on: _f.minKw == k,
                onTap: () => _set(_f.withKw(_f.minKw == k ? null : k)),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _liveSection() => _Section(
    key: _keys[3],
    title: 'Live status',
    child: Column(
      children: [
        _ToggleRow(
          icon: LucideIcons.circleCheck,
          title: 'Free now',
          sub: _freeN == 0
              ? 'Live status isn\'t shared by chargers around here yet'
              : '$_freeN around report a free port right now',
          value: _f.freeNow,
          onChanged: (b) => _set(_f.copyWith(freeNow: b)),
        ),
        _ToggleRow(
          icon: LucideIcons.clock,
          title: 'Open now',
          sub: _closedN == 0
              ? 'Hides chargers that are closed right now'
              : 'Hides $_closedN that are closed right now',
          value: _f.openNow,
          onChanged: (b) => _set(_f.copyWith(openNow: b)),
        ),
        _ToggleRow(
          icon: LucideIcons.badgeCheck,
          title: 'Hide unverified',
          sub: _unverifiedN == 0
              ? 'Hides chargers missing power or plug details'
              : 'Hides $_unverifiedN missing power or plug details',
          value: _f.verifiedOnly,
          onChanged: (b) => _set(_f.copyWith(verifiedOnly: b)),
          last: true,
        ),
      ],
    ),
  );

  Widget _accessSection() => _Section(
    key: _keys[4],
    title: 'Station access',
    note: 'Not stated counts as public.',
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final String a in kAccessKinds)
          _Choice(
            label: accessLabel(a),
            count: _accessN[a] ?? 0,
            on: _f.access.contains(a),
            onTap: () => _set(_f.copyWith(access: _toggle(_f.access, a))),
          ),
      ],
    ),
  );

  Widget _vehicleSection() => _Section(
    key: _keys[5],
    title: 'Vehicle',
    note: 'Matched by the plugs each charger has.',
    child: _Grid(
      columns: 2,
      children: [
        for (final FacetOption o in kVehicleKinds)
          _Tile(
            on: _f.vehicles.contains(o.id),
            count: _vehicleN[o.id] ?? 0,
            label: o.label,
            icon: (c) => Icon(o.icon, size: 24, color: c),
            onTap: () =>
                _set(_f.copyWith(vehicles: _toggle(_f.vehicles, o.id))),
          ),
      ],
    ),
  );

  Widget _placeSection() => _Section(
    key: _keys[6],
    title: 'Located at',
    note: 'Read from each charger\'s name and address.',
    child: _Grid(
      columns: 3,
      children: [
        for (final FacetOption o in kPlaceKinds)
          _Tile(
            on: _f.places.contains(o.id),
            count: _placeN[o.id] ?? 0,
            label: o.label,
            icon: (c) => Icon(o.icon, size: 22, color: c),
            onTap: () => _set(_f.copyWith(places: _toggle(_f.places, o.id))),
          ),
      ],
    ),
  );

  Widget _networkSection() {
    final List<String> names = _netN.keys.toList()
      ..sort((a, b) {
        if (a == kPowerbunkNetwork) return -1;
        if (b == kPowerbunkNetwork) return 1;
        final int c = _netN[b]!.compareTo(_netN[a]!);
        return c != 0 ? c : a.compareTo(b);
      });
    // Picked ones always show, even when not around.
    for (final String p in _f.networks) {
      if (!names.contains(p)) names.insert(0, p);
    }
    if (!names.contains(kPowerbunkNetwork)) names.insert(0, kPowerbunkNetwork);
    const int few = 9;
    final List<String> shown = _allNetworks || names.length <= few + 1
        ? names
        : names.take(few).toList();
    return _Section(
      key: _keys[7],
      title: 'Network',
      action: shown.length < names.length ? 'Show all ${names.length}' : null,
      onAction: () => setState(() => _allNetworks = true),
      child: _Grid(
        columns: 3,
        children: [
          for (final String name in shown)
            _Tile(
              on: _f.networks.contains(name),
              count: _netN[name] ?? 0,
              label: name,
              icon: (c) =>
                  _Monogram(name: name, on: _f.networks.contains(name)),
              onTap: () =>
                  _set(_f.copyWith(networks: _toggle(_f.networks, name))),
            ),
        ],
      ),
    );
  }

  Widget _ratingSection() => _Section(
    key: _keys[8],
    title: 'Rating',
    note: 'Google ratings. Chargers without one are hidden.',
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _Choice(
          label: 'Any',
          on: _f.minRating == null,
          onTap: () => _set(_f.copyWith(minRating: null)),
        ),
        for (final double r in kRatingOptions.reversed)
          _Choice(
            label: '${r == r.roundToDouble() ? r.round() : r}★ & up',
            count: _ratingN[r] ?? 0,
            on: _f.minRating == r,
            onTap: () => _set(_f.copyWith(minRating: r)),
          ),
      ],
    ),
  );

  Widget _priceSection() => _Section(
    key: _keys[9],
    title: 'Price per kWh',
    note: 'Only Powerbunk chargers list a price.',
    child: Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _Choice(
          label: 'Any',
          on: _f.maxPrice == null,
          onTap: () => _set(_f.withPrice(null)),
        ),
        for (final int p in kPriceOptions)
          _Choice(
            label: 'Up to ₹$p',
            count: _priceN[p] ?? 0,
            on: _f.maxPrice == p,
            onTap: () => _set(_f.withPrice(p)),
          ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// Pieces

class _Section extends StatelessWidget {
  const _Section({
    super.key,
    required this.title,
    required this.child,
    this.note,
    this.action,
    this.onAction,
  });

  final String title;
  final String? note;
  final String? action;
  final VoidCallback? onAction;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: PbColors.ink,
                  ),
                ),
              ),
              if (action != null) _TextLink(action!, onAction),
            ],
          ),
          if (note != null) ...[
            const SizedBox(height: 2),
            Text(note!, style: PbText.bodySmall.copyWith(fontSize: 12.5)),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _TextLink extends StatelessWidget {
  const _TextLink(this.text, this.onTap);

  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Text(
          text,
          style: const TextStyle(
            fontFamily: PbText.family,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: PbColors.ink,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({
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
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: PbColors.backdrop,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 19, color: PbColors.ink),
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.icon,
    required this.on,
    required this.onTap,
    this.count,
  });

  final String label;
  final IconData icon;
  final bool on;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color fg = on ? PbColors.white : PbColors.ink;
    final bool empty = count == 0;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: PbMotion.quick,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: on ? PbColors.ink : PbColors.backdrop,
            borderRadius: BorderRadius.circular(PbRadii.chip),
          ),
          child: Opacity(
            opacity: empty ? 0.45 : 1,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(on ? LucideIcons.check : icon, size: 15, color: fg),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    '$count',
                    style: const TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: PbColors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _JumpTab extends StatelessWidget {
  const _JumpTab({
    super.key,
    required this.label,
    required this.current,
    required this.dot,
    required this.onTap,
  });

  final String label;
  final bool current;
  final bool dot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: current ? PbColors.ink : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 13.5,
                fontWeight: current ? FontWeight.w800 : FontWeight.w600,
                color: current ? PbColors.ink : PbColors.muted,
              ),
            ),
            if (dot) ...[
              const SizedBox(width: 4),
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: PbColors.ink,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A pill choice, with how many chargers around have it.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.label,
    required this.on,
    required this.onTap,
    this.count,
    this.icon,
  });

  final String label;
  final bool on;
  final int? count;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color fg = on ? PbColors.white : PbColors.ink;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: PbMotion.quick,
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: on ? PbColors.ink : PbColors.backdrop,
            borderRadius: BorderRadius.circular(PbRadii.chip),
          ),
          child: Opacity(
            opacity: count == 0 && !on ? 0.4 : 1,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 15, color: fg),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    '$count',
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: on ? const Color(0xB3FFFFFF) : PbColors.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.columns, required this.children});

  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        const double gap = 8;
        final double w = (c.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final Widget child in children)
              SizedBox(width: math.max(0, w), child: child),
          ],
        );
      },
    );
  }
}

/// A square-ish choice with a picture, label and count.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.on,
    required this.count,
    required this.label,
    required this.icon,
    required this.onTap,
    this.sub,
  });

  final bool on;
  final int count;
  final String label;
  final String? sub;
  final Widget Function(Color color) icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color fg = on ? PbColors.white : PbColors.ink;
    return Semantics(
      button: true,
      selected: on,
      label: '$label, $count around',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: PbMotion.quick,
          constraints: const BoxConstraints(minHeight: 96),
          padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
          decoration: BoxDecoration(
            color: on ? PbColors.ink : PbColors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: on ? PbColors.ink : PbColors.line),
          ),
          child: Opacity(
            opacity: count == 0 && !on ? 0.38 : 1,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: 32, child: Center(child: icon(fg))),
                    const SizedBox(height: 8),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: PbText.family,
                        fontSize: 12.5,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                    if (sub != null)
                      Text(
                        sub!,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: TextStyle(
                          fontFamily: PbText.family,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: on ? const Color(0xB3FFFFFF) : PbColors.muted,
                        ),
                      ),
                  ],
                ),
                if (count > 0)
                  Positioned(
                    top: -6,
                    right: -2,
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontFamily: PbText.family,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: on ? const Color(0xB3FFFFFF) : PbColors.muted,
                      ),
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

/// Initials in a circle for a network ("TP" for Tata Power).
class _Monogram extends StatelessWidget {
  const _Monogram({required this.name, required this.on});

  final String name;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final bool pb = name == kPowerbunkNetwork;
    final List<String> words = name
        .split(RegExp(r'[\s\-]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final String text = words.isEmpty
        ? '?'
        : words.take(2).map((w) => w[0].toUpperCase()).join();
    final Color bg = on
        ? PbColors.white
        : (pb ? PbColors.ink : PbColors.backdrop);
    final Color fg = on ? PbColors.ink : (pb ? PbColors.white : PbColors.ink);
    return Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: pb
          ? Icon(LucideIcons.plugZap, size: 16, color: fg)
          : Text(
              text,
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.title,
    required this.sub,
    required this.value,
    required this.onChanged,
    this.last = false,
  });

  final IconData icon;
  final String title;
  final String sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      toggled: value,
      label: title,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: last
                ? null
                : const Border(bottom: BorderSide(color: PbColors.line)),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: PbColors.ink),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: PbText.family,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: PbColors.ink,
                      ),
                    ),
                    Text(sub, style: PbText.bodySmall.copyWith(fontSize: 12.5)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _Switch(value: value),
            ],
          ),
        ),
      ),
    );
  }
}

class _Switch extends StatelessWidget {
  const _Switch({required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: PbMotion.quick,
      curve: PbMotion.curve,
      width: 46,
      height: 28,
      padding: const EdgeInsets.all(3),
      alignment: value ? Alignment.centerRight : Alignment.centerLeft,
      decoration: BoxDecoration(
        color: value ? PbColors.ink : const Color(0x290A0A0A),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Container(
        width: 22,
        height: 22,
        decoration: const BoxDecoration(
          color: PbColors.white,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.dark, this.onTap});

  final String label;
  final bool dark;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool off = onTap == null;
    return Semantics(
      button: true,
      enabled: !off,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: dark ? PbColors.ink : PbColors.white,
            borderRadius: BorderRadius.circular(PbRadii.button),
            border: dark ? null : Border.all(color: PbColors.line, width: 1.5),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: PbText.family,
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: dark
                  ? PbColors.white
                  : (off ? PbColors.muted : PbColors.ink),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Plug drawings

/// A simple line drawing of a plug face, so drivers match by shape.
class PlugGlyph extends StatelessWidget {
  const PlugGlyph({
    super.key,
    required this.id,
    this.size = 28,
    this.color = PbColors.ink,
  });

  final String id;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _PlugPainter(id, color),
    );
  }
}

class _PlugPainter extends CustomPainter {
  _PlugPainter(this.id, this.color);

  final String id;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width);
    final Paint line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.055
      ..strokeCap = StrokeCap.round;
    final Paint pin = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.045;

    void dot(double x, double y, double r) =>
        canvas.drawCircle(Offset(x, y), r, pin);

    // Type 2 face: a circle with a flat top, 7 pins (5 when [dc]).
    void type2(bool dc) {
      const double cx = 0.5, cy = 0.53, r = 0.42;
      const double a = 0.985; // where the flat top meets the circle
      final Path p = Path()
        ..addArc(
          Rect.fromCircle(center: const Offset(cx, cy), radius: r),
          -a,
          math.pi + 2 * a,
        )
        ..close();
      canvas.drawPath(p, line);
      if (!dc) {
        dot(0.38, 0.30, 0.055);
        dot(0.62, 0.30, 0.055);
      }
      dot(0.27, 0.52, 0.07);
      dot(0.5, 0.52, 0.07);
      dot(0.73, 0.52, 0.07);
      dot(0.38, 0.74, 0.07);
      dot(0.62, 0.74, 0.07);
    }

    // Type 1 face: round, 3 big pins and 2 small.
    void type1() {
      canvas.drawCircle(const Offset(0.5, 0.5), 0.42, line);
      dot(0.34, 0.40, 0.085);
      dot(0.66, 0.40, 0.085);
      dot(0.5, 0.70, 0.085);
      dot(0.30, 0.66, 0.045);
      dot(0.70, 0.66, 0.045);
    }

    // DC add-on under a Type 1/2 head (CCS).
    void combo(void Function() head) {
      canvas.save();
      canvas.translate(0.17, 0);
      canvas.scale(0.66);
      head();
      canvas.restore();
      final RRect box = RRect.fromLTRBR(
        0.2,
        0.7,
        0.8,
        0.97,
        const Radius.circular(0.13),
      );
      canvas.drawRRect(box, line);
      dot(0.37, 0.835, 0.075);
      dot(0.63, 0.835, 0.075);
    }

    switch (id) {
      case 'Type 2':
        type2(false);
      case 'CCS2':
        combo(() => type2(true));
      case 'Type 1':
        type1();
      case 'CCS1':
        combo(type1);
      case 'CHAdeMO':
        canvas.drawCircle(const Offset(0.5, 0.5), 0.42, line);
        dot(0.32, 0.5, 0.11);
        dot(0.68, 0.5, 0.11);
        dot(0.5, 0.24, 0.045);
        dot(0.5, 0.76, 0.045);
        dot(0.5, 0.5, 0.045);
      case 'GB/T':
        canvas.drawCircle(const Offset(0.5, 0.5), 0.42, line);
        dot(0.33, 0.62, 0.1);
        dot(0.67, 0.62, 0.1);
        dot(0.5, 0.62, 0.045);
        dot(0.3, 0.36, 0.05);
        dot(0.43, 0.3, 0.05);
        dot(0.57, 0.3, 0.05);
        dot(0.7, 0.36, 0.05);
      case '3-pin':
        final Path t = Path()
          ..moveTo(0.5, 0.1)
          ..quadraticBezierTo(0.56, 0.1, 0.6, 0.17)
          ..lineTo(0.9, 0.74)
          ..quadraticBezierTo(0.93, 0.86, 0.8, 0.88)
          ..lineTo(0.2, 0.88)
          ..quadraticBezierTo(0.07, 0.86, 0.1, 0.74)
          ..lineTo(0.4, 0.17)
          ..quadraticBezierTo(0.44, 0.1, 0.5, 0.1)
          ..close();
        canvas.drawPath(t, line);
        dot(0.5, 0.38, 0.085);
        dot(0.33, 0.68, 0.07);
        dot(0.67, 0.68, 0.07);
      case 'Tesla':
        final Path t = Path()
          ..moveTo(0.5, 0.08)
          ..cubicTo(0.86, 0.08, 0.95, 0.34, 0.86, 0.6)
          ..cubicTo(0.78, 0.84, 0.64, 0.93, 0.5, 0.93)
          ..cubicTo(0.36, 0.93, 0.22, 0.84, 0.14, 0.6)
          ..cubicTo(0.05, 0.34, 0.14, 0.08, 0.5, 0.08)
          ..close();
        canvas.drawPath(t, line);
        dot(0.35, 0.58, 0.1);
        dot(0.65, 0.58, 0.1);
        dot(0.5, 0.78, 0.05);
        dot(0.4, 0.3, 0.045);
        dot(0.6, 0.3, 0.045);
      default:
        canvas.drawCircle(const Offset(0.5, 0.5), 0.42, line);
        dot(0.5, 0.5, 0.1);
    }
  }

  @override
  bool shouldRepaint(_PlugPainter old) => old.id != id || old.color != color;
}
