// lib/screens/host_tab.dart
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/tour/tour_overlay.dart';
import 'package:powerbunkhost/features/tour/tour_steps.dart';
import 'package:powerbunkhost/features/tour/tour_store.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/models/home_data.dart';
import 'package:powerbunkhost/widgets/charger_card.dart';
import 'package:powerbunkhost/widgets/host_requests.dart';
import 'package:powerbunkhost/services/engagement_repository.dart';
import 'package:provider/provider.dart';
import 'package:powerbunkhost/widgets/pb_badged.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_footer.dart';
import 'package:powerbunkhost/widgets/pb_header.dart';
import 'package:powerbunkhost/widgets/pb_wordmark.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';
import 'package:powerbunkhost/widgets/pb_motion.dart';

/// Host tab: the host's chargers (all of them, or the one picked with a
/// chip), then a small dashboard.
class HostTab extends StatefulWidget {
  const HostTab({
    super.key,
    required this.data,
    required this.onAdd,
    required this.onEdit,
    required this.onShowOnMap,
    required this.onDetails,
    required this.onBell,
    required this.onProfile,
    this.onMap,
    this.onRetry,
    this.onAnswer,
    this.onAccepting,
    this.active = false,
  });

  /// True while the Host side is the one on screen; its first-time tips
  /// only start then.
  final bool active;

  /// Accept / decline / done on a charging request.
  final void Function(ChargeRequest, HostAnswer)? onAnswer;

  /// The "Accepting requests" switch.
  final ValueChanged<bool>? onAccepting;

  /// Back to the map (there is no bottom bar).
  final VoidCallback? onMap;

  /// Loads the chargers again after they couldn't be loaded.
  final VoidCallback? onRetry;

  final HomeData data;
  final VoidCallback onAdd;
  final void Function(Charger) onEdit;
  final void Function(Charger) onShowOnMap;
  final void Function(Charger) onDetails;
  final VoidCallback onBell;
  final VoidCallback onProfile;

  @override
  State<HostTab> createState() => _HostTabState();
}

class _HostTabState extends State<HostTab> {
  // ---------- first-time tips ----------

  final GlobalKey _listKey = GlobalKey(); // "List my charging space" or Add
  final GlobalKey _acceptKey = GlobalKey();
  final GlobalKey _earnedKey = GlobalKey();
  final ScrollController _scroll = ScrollController();
  late final TourStarter _tourStarter = TourStarter(
    ready: () =>
        mounted && _tourDue != null && (ModalRoute.isCurrentOf(context) ?? true),
    start: () => _startTour(_tourDue!),
  );

  /// The tips already shown on this phone; null until that is known.
  Set<TourSet>? _toursSeen;
  bool _touring = false;

  bool get _hasLive => data.chargers.any(_isLive);

  /// The tips this host should see now, if any.
  TourSet? get _tourDue {
    final Set<TourSet>? seen = _toursSeen;
    if (!widget.active || seen == null || data.loading || data.hasError) {
      return null;
    }
    final TourSet? now = data.isEmpty
        ? TourSet.hostStart
        : _hasLive
        ? TourSet.hostLive
        : null;
    return seen.contains(now) ? null : now;
  }

  @override
  void initState() {
    super.initState();
    TourLauncher.host = _replayTour;
    _loadToursSeen();
  }

  Future<void> _loadToursSeen() async {
    const TourStore store = TourStore();
    final Set<TourSet> seen = {
      for (final TourSet s in TourSet.values)
        if (await store.seen(s)) s,
    };
    if (!mounted) return;
    _toursSeen = seen;
    _armTour();
  }

  void _armTour() => _tourDue == null ? _tourStarter.stop() : _tourStarter.arm();

  @override
  void didUpdateWidget(HostTab old) {
    super.didUpdateWidget(old);
    _armTour();
  }

  @override
  void dispose() {
    if (TourLauncher.host == _replayTour) TourLauncher.host = null;
    _tourStarter.stop();
    _scroll.dispose();
    super.dispose();
  }

  void _replayTour() {
    if (!mounted || data.loading || data.hasError) return;
    _startTour(_hasLive ? TourSet.hostLive : TourSet.hostStart);
  }

  Future<void> _startTour(TourSet set) async {
    if (_touring) return;
    _touring = true;
    _tourStarter.stop();
    _toursSeen?.add(set);
    const TourStore().markSeen(set);
    final TourEnd? end = await showTour(
      context,
      steps: set == TourSet.hostLive
          ? [
              TourStep(
                title: 'You are live',
                body:
                    'Drivers can now ask to charge, and you accept or '
                    'decline. Switch off to pause.',
                target: () => rectOf(_acceptKey),
                radius: PbRadii.row + 6,
                prepare: () => _reveal(_acceptKey, fromTop: true),
              ),
              TourStep(
                title: 'Your earnings',
                body:
                    'Drivers pay you at the charger. Tap Charging done, add '
                    'the amount, and it shows here.',
                target: () => rectOf(_earnedKey),
                radius: PbRadii.row + 6,
                prepare: () => _reveal(_earnedKey),
              ),
            ]
          : [
              TourStep(
                title: 'List your charger',
                body:
                    'Tell us where it is, the plug and your price. We check '
                    'it, then drivers can find it.',
                target: () => rectOf(_listKey),
                onTarget: widget.onAdd,
              ),
            ],
    );
    _touring = false;
    if (!mounted) return;
    if (_scroll.hasClients && _scroll.offset > 0) {
      _scroll.animateTo(0, duration: PbMotion.sheet, curve: PbMotion.curve);
    }
    if (end == TourEnd.skipped) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(pbSnack(kTourSkipped));
    }
  }

  /// Scrolls the list until [key]'s widget is in the middle of it. Rows far
  /// down don't exist until the list gets near them.
  Future<void> _reveal(GlobalKey key, {bool fromTop = false}) async {
    if (!_scroll.hasClients) return;
    final ScrollPosition pos = _scroll.position;
    if (fromTop && pos.pixels > 0) pos.jumpTo(0);
    while (mounted &&
        key.currentContext == null &&
        pos.pixels < pos.maxScrollExtent) {
      await pos.animateTo(
        (pos.pixels + pos.viewportDimension * 0.8).clamp(
          0,
          pos.maxScrollExtent,
        ),
        duration: PbMotion.quick,
        curve: Curves.linear,
      );
    }
    final BuildContext? c = key.currentContext;
    if (c == null || !c.mounted) return;
    await Scrollable.ensureVisible(
      c,
      alignment: 0.5,
      duration: pbReduceMotion(c) ? Duration.zero : PbMotion.slide,
      curve: PbMotion.curve,
    );
  }

  /// null = "All" (overview of every live charger).
  String? _selectedId;

  // Views / Directions / Saves for the chargers shown (fetched per scope).
  String _engKey = '';
  Future<Map<String, int>>? _engFuture;

  Future<Map<String, int>> _engagement(List<Charger> scope) {
    final List<String> ids = [for (final Charger c in scope) c.id];
    final String key = ids.join(',');
    if (key != _engKey || _engFuture == null) {
      _engKey = key;
      _engFuture = context.read<EngagementRepository>().totals(ids);
    }
    return _engFuture!;
  }

  HomeData get data => widget.data;

  /// "Home Socket 2". If two chargers would share a label, add the place.
  String _chipLabel(Charger c) {
    String base(Charger x) =>
        x.seq > 1 ? '${x.kind.label} ${x.seq}' : x.kind.label;
    final bool clash = data.chargers.any(
      (o) => o.id != c.id && base(o) == base(c),
    );
    return clash && c.locality.isNotEmpty
        ? '${base(c)} · ${c.locality}'
        : base(c);
  }

  static const String _priceUnit = '/kWh';

  String _priceText(List<Charger> scope) {
    final List<int> p = scope.map((c) => c.price).whereType<int>().toList();
    if (p.isEmpty) return '—';
    p.sort();
    final String lo = '₹${p.first}';
    return p.first == p.last ? '$lo$_priceUnit' : '$lo–${p.last}$_priceUnit';
  }

  String _gunsText(List<Charger> scope) {
    final int n = scope.fold<int>(0, (s, c) => s + c.gunCount);
    return n == 0 ? '—' : '$n';
  }

  static bool _isLive(Charger c) => c.stage == ChargerStage.live;

  // ---------- numbers for the dashboard (scope = shown chargers) ----------

  Iterable<ChargeRequest> _reqs(List<Charger> scope) {
    final Set<String> ids = {for (final Charger c in scope) c.id};
    return data.requests.where((r) => ids.contains(r.chargerId));
  }

  int _inUse(List<Charger> scope) =>
      scope.where((c) => data.busyIds.contains(c.id)).length;

  int _free(List<Charger> scope) => !data.accepting
      ? 0
      : scope.where((c) => _isLive(c) && !data.busyIds.contains(c.id)).length;

  int _today(List<Charger> scope) {
    final DateTime now = DateTime.now();
    return _reqs(scope).where((r) {
      final DateTime? t = r.createdAt;
      return t != null &&
          t.year == now.year &&
          t.month == now.month &&
          t.day == now.day;
    }).length;
  }

  String _earned(List<Charger> scope) {
    final DateTime now = DateTime.now();
    final int sum = _reqs(scope)
        .where(
          (r) =>
              r.status == RequestStatus.done &&
              r.createdAt != null &&
              r.createdAt!.year == now.year &&
              r.createdAt!.month == now.month,
        )
        .fold<int>(0, (s, r) => s + (r.amount ?? 0));
    return '₹$sum';
  }

  Charger? get _selected =>
      data.chargers.where((c) => c.id == _selectedId).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final bool hasChargers = !data.loading && !data.hasError && !data.isEmpty;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          _header(),
          if (hasChargers) _titleRow(),
          Expanded(child: _body()),
          if (!hasChargers)
            PbFooter(
              child: data.hasError && widget.onRetry != null
                  ? PbButton(
                      label: 'Try again',
                      icon: LucideIcons.refreshCw300,
                      onPressed: widget.onRetry,
                    )
                  : PbButton(
                key: _listKey,
                label: 'List my charging space',
                icon: LucideIcons.plus300,
                gradient: true,
                onPressed: data.loading || data.hasError ? null : widget.onAdd,
              ),
            ),
        ],
      ),
    );
  }

  /// Stays put while the list scrolls under it, so Add is in view on every
  /// phone and never covers a charger.
  Widget _titleRow() => Padding(
    padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
    child: Row(
      children: [
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text('Your chargers', style: PbText.h1),
          ),
        ),
        const SizedBox(width: 12),
        _AddButton(key: _listKey, onTap: widget.onAdd),
      ],
    ),
  );

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: SizedBox(
        height: 56,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  children: [
                    PbWordmark(
                      height: PbWordmark.barHeight,
                      color: PbColors.ink,
                    ),
                    if (widget.onMap != null) ...[
                      const SizedBox(width: 12),
                      _MapButton(onTap: widget.onMap!),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Row(
              children: [
                PbBadged(
                  label: data.bellLabel,
                  child: PbIconButton(
                    icon: LucideIcons.bell300,
                    label: 'Notifications',
                    onTap: widget.onBell,
                  ),
                ),
                const SizedBox(width: 8),
                PbBadged(
                  label: data.profileIncomplete ? '!' : null,
                  child: PbIconButton(
                    icon: LucideIcons.user300,
                    label: 'Profile',
                    onTap: widget.onProfile,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (data.loading) {
      return Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: PbColors.ink,
          ),
        ),
      );
    }
    if (data.hasError) {
      return const _Message(
        title: "Couldn't load your chargers",
        body: 'Check your connection and try again.',
      );
    }
    if (data.isEmpty) {
      return const _Message(
        title: 'No chargers yet',
        body: 'List your first charging space and it will show up here.',
      );
    }

    final List<Charger> all = data.chargers;
    final int live = all.where(_isLive).length;
    final Charger? sel = _selected;
    final List<Charger> shown = sel != null ? [sel] : all;
    // Views, requests and prices only exist for live chargers.
    final List<Charger> scope = sel != null
        ? [sel]
        : all.where(_isLive).toList();

    return ListView(
      controller: _scroll,
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        28 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        // Requests first: they are the only thing here that can't wait.
        for (final ChargeRequest r in data.openRequests) ...[
          HostRequestTile(
            request: r,
            onAnswer: (x, a) => widget.onAnswer?.call(x, a),
          ),
          const SizedBox(height: 10),
        ],
        if (live > 0) ...[
          _AcceptingSwitch(
            key: _acceptKey,
            on: data.accepting,
            onChanged: widget.onAccepting,
          ),
          const SizedBox(height: 14),
        ],
        if (all.length > 1) ...[
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              children: [
                _Chip(
                  label: 'All',
                  selected: sel == null,
                  onTap: () => setState(() => _selectedId = null),
                ),
                for (final Charger c in all) ...[
                  const SizedBox(width: 8),
                  _Chip(
                    label: _chipLabel(c),
                    selected: sel?.id == c.id,
                    onTap: () => setState(() => _selectedId = c.id),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        for (final Charger c in shown) ...[
          ChargerCard(
            key: ValueKey(c.id),
            charger: c,
            name: c.displayName(data.firstName),
            address: c.addressTitle.isNotEmpty
                ? c.addressTitle
                : c.addressSubtitle,
            onTap: () => widget.onEdit(c),
            onMap: () => widget.onShowOnMap(c),
            onDetails: () => widget.onDetails(c),
          ),
          const SizedBox(height: 14),
        ],
        const SizedBox(height: 6),
        Text(
          shown.length > 1 ? 'All together' : 'This charger',
          style: PbText.input.copyWith(fontSize: 15),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _Stat(value: '${shown.length}', label: 'Chargers'),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Stat(value: '${_free(scope)}', label: 'Free now'),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Stat(value: '${_inUse(scope)}', label: 'In use'),
            ),
          ],
        ),
        // The rest show once a charger is live, instead of ten zeros. (H6)
        if (live == 0) ...[
          const SizedBox(height: 12),
          Text(
            'Views, requests and earnings show here once a charger is live.',
            style: PbText.bodySmall,
          ),
        ] else ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  value: '${_today(scope)}',
                  label: 'Requests today',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Stat(
                  key: _earnedKey,
                  value: _earned(scope),
                  label: 'This month',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FutureBuilder<Map<String, int>>(
            future: _engagement(scope),
            builder: (context, snap) {
              String v(String k) =>
                  snap.hasData ? '${snap.data![k] ?? 0}' : '—';
              return Row(
                children: [
                  Expanded(
                    child: _Stat(value: v('view'), label: 'Views'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Stat(value: v('directions'), label: 'Directions'),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Stat(value: v('save'), label: 'Saves'),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _Stat(value: _priceText(scope), label: 'Price'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Stat(value: _gunsText(scope), label: 'Guns'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'This month = what drivers paid you, as noted when you mark '
            'charging done.',
            style: PbText.bodySmall,
          ),
        ],
      ],
    );
  }
}

/// Host switch: drivers can send requests to the live chargers. Shown once
/// a charger is live.
class _AcceptingSwitch extends StatelessWidget {
  const _AcceptingSwitch({
    super.key,
    required this.on,
    required this.onChanged,
  });

  final bool on;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(PbRadii.row),
        boxShadow: PbColors.cardShadow,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Accepting requests',
                  style: TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: PbColors.ink,
                  ),
                ),
                Text(
                  on
                      ? 'Drivers can request your free chargers'
                      : 'Paused: drivers see "Not taking requests"',
                  style: PbText.bodySmall.copyWith(fontSize: 13),
                ),
              ],
            ),
          ),
          Switch(
            value: on,
            onChanged: onChanged,
            thumbColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected)
                  ? PbColors.onBrand
                  : (PbPalette.isDark ? PbColors.muted : PbColors.white),
            ),
            trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
            trackColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected)
                  ? PbColors.brand
                  : PbColors.cardEdge,
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color fg = selected ? PbColors.onBrand : PbColors.ink;
    return PbPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: PbMotion.quick,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: selected ? PbColors.brand : PbColors.white,
          borderRadius: BorderRadius.circular(PbRadii.chip),
          border: Border.all(color: selected ? PbColors.brand : PbColors.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({super.key, required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(PbRadii.row),
        boxShadow: PbColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: PbCountText(
              value,
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 26,
                fontWeight: FontWeight.w600,
                height: 1.1,
                color: PbColors.ink,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: PbText.family,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: PbColors.muted,
            ),
          ),
        ],
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: PbPressable(
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: PbColors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: PbColors.cardShadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(LucideIcons.map300, size: 18, color: PbColors.indigo),
            const SizedBox(width: 8),
            Text('Go to map', style: PbText.chip.copyWith(fontSize: 14.5)),
          ],
        ),
      ),
    ),
  );
}

class _AddButton extends StatelessWidget {
  const _AddButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Add a charger',
      excludeSemantics: true,
      onTap: onTap,
      child: PbPressable(
        onTap: onTap,
        child: Container(
          height: 46,
          padding: const EdgeInsets.fromLTRB(14, 0, 18, 0),
          decoration: BoxDecoration(
            color: PbColors.brand,
            borderRadius: BorderRadius.circular(PbRadii.button),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(LucideIcons.plus300, size: 19, color: PbColors.onBrand),
              const SizedBox(width: 6),
              Text('Add', style: PbText.button.copyWith(fontSize: 16)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: PbColors.brand,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                LucideIcons.zap300,
                size: 34,
                color: PbColors.onBrand,
              ),
            ),
            const SizedBox(height: 20),
            Text(title, textAlign: TextAlign.center, style: PbText.cardTitle),
            const SizedBox(height: 8),
            Text(body, textAlign: TextAlign.center, style: PbText.body),
          ],
        ),
      ),
    );
  }
}
