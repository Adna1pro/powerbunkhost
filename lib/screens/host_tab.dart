// lib/screens/host_tab.dart
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/models/home_data.dart';
import 'package:powerbunkhost/screens/my_chargers_screen.dart';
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
import 'package:powerbunkhost/widgets/pb_tap_card.dart';
import 'package:powerbunkhost/widgets/pb_motion.dart';

/// Host tab: a one-line status banner, charger chips and a small dashboard.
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
    this.onAnswer,
    this.onAccepting,
  });

  /// Accept / decline / done on a charging request.
  final void Function(ChargeRequest, HostAnswer)? onAnswer;

  /// The "Accepting requests" switch.
  final ValueChanged<bool>? onAccepting;

  /// Back to the map (there is no bottom bar).
  final VoidCallback? onMap;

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

  static const int _maxChips = 3;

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

  void _openAll() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MyChargersScreen(
          chargers: data.chargers,
          firstName: data.firstName,
          onEdit: widget.onEdit,
          onShowOnMap: widget.onShowOnMap,
          onDetails: widget.onDetails,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool showFab = !data.loading && !data.hasError && !data.isEmpty;

    return SafeArea(
      bottom: false,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Column(
            children: [
              _header(),
              Expanded(child: _body()),
              if (!showFab)
                PbFooter(
                  child: PbButton(
                    label: 'List my charging space',
                    icon: LucideIcons.plus300,
                    gradient: true,
                    onPressed: data.loading || data.hasError
                        ? null
                        : widget.onAdd,
                  ),
                ),
            ],
          ),
          if (showFab)
            Positioned(
              right: 24,
              bottom: 20,
              child: _AddButton(onTap: widget.onAdd),
            ),
        ],
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: SizedBox(
        height: 56,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                if (widget.onMap != null) ...[
                  PbIconButton(
                    icon: LucideIcons.map300,
                    label: 'Back to map',
                    onTap: widget.onMap,
                  ),
                  const SizedBox(width: 10),
                ],
                PbWordmark(height: PbWordmark.barHeight, color: PbColors.ink),
              ],
            ),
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
        body: 'Check your connection and reopen the app.',
      );
    }
    if (data.isEmpty) {
      return const _Message(
        title: 'No chargers yet',
        body: 'List your first charging space and it will show up here.',
      );
    }

    final List<Charger> all = data.chargers;
    final int total = all.length;
    final int live = all.where(_isLive).length;
    final Charger? sel = _selected;
    final List<Charger> scope = sel != null
        ? [sel]
        : all.where(_isLive).toList();

    // First few chargers as chips; keep the selected one visible.
    final List<Charger> visible = all.take(_maxChips).toList();
    if (sel != null && !visible.any((c) => c.id == sel.id)) {
      visible[_maxChips - 1] = sel;
    }
    final int hidden = total - visible.length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 110),
      children: [
        Text('Your chargers', style: PbText.h1),
        const SizedBox(height: 16),
        // Requests first: they are the only thing here that can't wait.
        for (final ChargeRequest r in data.openRequests) ...[
          HostRequestTile(
            request: r,
            onAnswer: (x, a) => widget.onAnswer?.call(x, a),
          ),
          const SizedBox(height: 10),
        ],
        _AcceptingSwitch(
          on: data.accepting,
          live: live,
          onChanged: widget.onAccepting,
        ),
        const SizedBox(height: 10),
        _Banner(live: live, total: total, onTap: _openAll),
        const SizedBox(height: 14),
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              _Chip(
                label: 'All',
                selected: sel == null,
                onTap: () => setState(() => _selectedId = null),
              ),
              for (final Charger c in visible) ...[
                const SizedBox(width: 8),
                _Chip(
                  label: _chipLabel(c),
                  dot: _isLive(c) ? _Dot.filled : _Dot.hollow,
                  selected: sel?.id == c.id,
                  onTap: () => setState(() => _selectedId = c.id),
                ),
              ],
              if (hidden > 0) ...[
                const SizedBox(width: 8),
                _Chip(label: '+$hidden', selected: false, onTap: _openAll),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),
        Text(
          sel == null ? 'Overview · live chargers' : 'This charger',
          style: TextStyle(
            fontFamily: PbText.family,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: PbColors.muted,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _Stat(value: '${scope.length}', label: 'Chargers'),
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
        // Day one: 3 tiles and the next step. The rest show once a
        // charger is live, instead of ten zeros. (H6)
        if (live == 0) ...[
          const SizedBox(height: 12),
          Text(
            'Next step: add your charger details and submit them. Views, '
            'requests and earnings show here once a charger is live.',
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
                child: _Stat(value: _earned(scope), label: 'This month'),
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
        if (sel != null) ...[
          const SizedBox(height: 22),
          ChargerCard(
            key: ValueKey(sel.id),
            charger: sel,
            name: sel.displayName(data.firstName),
            address: sel.addressTitle.isNotEmpty
                ? sel.addressTitle
                : sel.addressSubtitle,
            onTap: () => widget.onEdit(sel),
            onMap: () => widget.onShowOnMap(sel),
            onDetails: () => widget.onDetails(sel),
          ),
        ],
      ],
    );
  }
}

/// Host switch: drivers can send requests to the live chargers.
class _AcceptingSwitch extends StatelessWidget {
  const _AcceptingSwitch({
    required this.on,
    required this.live,
    required this.onChanged,
  });

  final bool on;
  final int live;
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
                  live == 0
                      ? 'Turns on when a charger is live'
                      : on
                      ? 'Drivers can request your free chargers'
                      : 'Paused: drivers see "Not taking requests"',
                  style: PbText.bodySmall.copyWith(fontSize: 13),
                ),
              ],
            ),
          ),
          // Off and disabled until a charger is live. (H4)
          Switch(
            value: live > 0 && on,
            onChanged: live == 0 ? null : onChanged,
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

/// One line: "3 of 5 chargers live". Tap to open My chargers.
class _Banner extends StatelessWidget {
  const _Banner({required this.live, required this.total, required this.onTap});

  final int live;
  final int total;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final String text = total == 1
        ? (live == 1 ? 'Your charger is live' : 'Your charger is not live yet')
        : (live == total
              ? 'All $total chargers live'
              : '$live of $total chargers live');
    return Semantics(
      button: true,
      child: PbTapCard(
        onTap: onTap,
        radius: PbRadii.row,
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        builder: (context, lit, pressed) => Row(
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: live > 0 ? PbColors.freeDot : PbColors.faint,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontFamily: PbText.family,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: PbColors.ink,
                ),
              ),
            ),
            PbArrow(pressed: pressed),
          ],
        ),
      ),
    );
  }
}

enum _Dot { none, filled, hollow }

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.dot = _Dot.none,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final _Dot dot;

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
            if (dot != _Dot.none) ...[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: dot == _Dot.filled ? fg : Colors.transparent,
                  shape: BoxShape.circle,
                  border: Border.all(color: fg, width: 1.3),
                ),
              ),
              const SizedBox(width: 7),
            ],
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
  const _Stat({required this.value, required this.label});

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

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Add a charger',
      child: PbPressable(
        onTap: onTap,
        child: Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            color: PbColors.brand,
            shape: BoxShape.circle,
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Icon(LucideIcons.plus300, size: 26, color: PbColors.onBrand),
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
