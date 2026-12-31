import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/models/charge_session.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/services/request_repository.dart';
import 'package:powerbunkhost/services/session_repository.dart';
import 'package:powerbunkhost/services/vehicle_repository.dart';
import 'package:powerbunkhost/widgets/pb_confirm_dialog.dart';
import 'package:powerbunkhost/widgets/pb_header.dart';
import 'package:provider/provider.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// The one accent on this screen: green, for the planet.
Color get kLeafGreen =>
    PbPalette.pick(const Color(0xFF15803D), const Color(0xFF5CCB85));

/// The same green on the black savings panel.
const Color _panelGreen = Color(0xFF5CCB85);

/// "₹1,23,456" (Indian grouping, no paise).
String inr(double v) {
  final bool neg = v < 0;
  final String d = v.abs().round().toString();
  String out;
  if (d.length <= 3) {
    out = d;
  } else {
    final String last = d.substring(d.length - 3);
    String rest = d.substring(0, d.length - 3);
    final List<String> parts = [];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    out = '${parts.join(',')},$last';
  }
  return '${neg ? '−' : ''}₹$out';
}

/// 0 decimals from 100 up, 1 below.
String num1(double v) {
  if (v.abs() >= 100) return v.round().toString();
  final String s = v.toStringAsFixed(1);
  return s.endsWith('.0') ? s.substring(0, s.length - 2) : s;
}

/// Money, energy and CO₂ saved by driving electric, against petrol.
/// From Powerbunk charges the host marked done, plus charges the driver
/// logged by hand anywhere.
class GreenImpactScreen extends StatefulWidget {
  const GreenImpactScreen({super.key});

  @override
  State<GreenImpactScreen> createState() => _GreenImpactScreenState();
}

class _GreenImpactScreenState extends State<GreenImpactScreen> {
  bool _month = true;
  double _estKm = 1000;

  late final Stream<List<ChargeRequest>> _requests;
  late final Stream<List<ChargeSession>> _logged;
  late final Stream<List<Vehicle>> _vehicles;

  @override
  void initState() {
    super.initState();
    _requests = context.read<RequestRepository>().watchMine();
    _logged = context.read<SessionRepository>().watch();
    _vehicles = context.read<VehicleRepository>().watch();
  }

  static bool _thisMonth(DateTime d) {
    final DateTime n = DateTime.now();
    return d.year == n.year && d.month == n.month;
  }

  Future<void> _remove(ChargeSession s) async {
    final bool ok = await showPbConfirm(
      context,
      title: 'Remove this charge?',
      message:
          '${num1(s.kwh)} kWh for ${inr(s.cost.toDouble())}. '
          'Your totals will update.',
      confirmLabel: 'Remove',
    );
    if (!ok || !mounted) return;
    try {
      await context.read<SessionRepository>().delete(s.id);
    } catch (_) {
      if (mounted) _snack("Couldn't remove it. Try again.");
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PbColors.sheet,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: PbHeader(
                onBack: () => Navigator.of(context).maybePop(),
                center: Text('Green impact', style: PbText.cardTitle),
              ),
            ),
            Expanded(
              child: StreamBuilder<List<Vehicle>>(
                stream: _vehicles,
                builder: (context, vs) => StreamBuilder<List<ChargeRequest>>(
                  stream: _requests,
                  builder: (context, rs) => StreamBuilder<List<ChargeSession>>(
                    stream: _logged,
                    builder: (context, ls) {
                      final bool loading = !rs.hasData && !rs.hasError;
                      VehicleType type = VehicleType.car;
                      for (final Vehicle v in vs.data ?? const <Vehicle>[]) {
                        if (v.active) type = v.type;
                      }
                      final List<ChargeSession> all = [
                        for (final ChargeRequest r
                            in rs.data ?? const <ChargeRequest>[])
                          if (ChargeSession.fromRequest(r)
                              case final ChargeSession s)
                            s,
                        ...?ls.data,
                      ]..sort((a, b) => b.at.compareTo(a.at));
                      final List<ChargeSession> shown = _month
                          ? all.where((s) => _thisMonth(s.at)).toList()
                          : all;
                      return _body(
                        type: type,
                        all: all,
                        shown: shown,
                        loading: loading,
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body({
    required VehicleType type,
    required List<ChargeSession> all,
    required List<ChargeSession> shown,
    required bool loading,
  }) {
    final GreenImpact g = GreenImpact.of(shown, type);
    final GreenImpact life = GreenImpact.of(all, type);
    // The estimate uses what the driver really pays, once we know it.
    final double price = life.kwh > 0
        ? life.paid / life.kwh
        : ImpactRates.typicalPricePerKwh.toDouble();
    final bool empty = shown.isEmpty;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
      children: [
        Center(
          child: _Segment(
            left: 'This month',
            right: 'All time',
            leftOn: _month,
            onChanged: (m) => setState(() => _month = m),
          ),
        ),
        const SizedBox(height: 16),
        _Hero(impact: g, type: type, empty: empty, loading: loading),
        const SizedBox(height: 12),
        _StatsGrid(impact: g),
        if (!empty) ...[const SizedBox(height: 12), _Compare(impact: g)],
        const SizedBox(height: 28),
        Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: 'Charging sessions',
                  children: [
                    TextSpan(
                      text: '  ${shown.length}',
                      style: TextStyle(color: PbColors.muted),
                    ),
                  ],
                ),
                style: TextStyle(
                  fontFamily: PbText.family,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: PbColors.ink,
                ),
              ),
            ),
            _SmallPill(
              icon: LucideIcons.plus300,
              label: 'Log a charge',
              onTap: () => showLogChargeSheet(context),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (empty)
          Container(
            margin: const EdgeInsets.only(top: 6),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: PbColors.backdrop,
              borderRadius: BorderRadius.circular(PbRadii.row),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.sprout300, size: 22, color: kLeafGreen),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${_month ? 'No charges this month yet.' : 'No charges yet.'} '
                    'Request a Powerbunk charger, or log a charge you '
                    'made anywhere.',
                    style: PbText.bodySmall.copyWith(fontSize: 13.5),
                  ),
                ),
              ],
            ),
          )
        else
          for (final ChargeSession s in shown.take(50))
            _SessionRow(
              session: s,
              onRemove: s.powerbunk ? null : () => _remove(s),
            ),
        const SizedBox(height: 24),
        _Estimator(
          km: _estKm,
          type: type,
          price: price,
          onKm: (k) => setState(() => _estKm = k),
        ),
        const SizedBox(height: 18),
        _Assumptions(type: type),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Log a charge

/// A small form to log a charge made anywhere (kWh and ₹).
Future<void> showLogChargeSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _LogSheet(),
  );
}

class _LogSheet extends StatefulWidget {
  const _LogSheet();

  @override
  State<_LogSheet> createState() => _LogSheetState();
}

class _LogSheetState extends State<_LogSheet> {
  final TextEditingController _kwh = TextEditingController();
  final TextEditingController _cost = TextEditingController();
  final TextEditingController _name = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _kwh.dispose();
    _cost.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final double? kwh = double.tryParse(_kwh.text.trim());
    final int? cost = int.tryParse(_cost.text.trim());
    if (kwh == null || kwh <= 0 || kwh > 300) {
      setState(() => _error = 'Enter the energy: 0.1 to 300 kWh.');
      return;
    }
    if (cost == null || cost < 0 || cost > 50000) {
      setState(() => _error = 'Enter what you paid in ₹ (0 if free).');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final SessionRepository repo = context.read<SessionRepository>();
    final NavigatorState nav = Navigator.of(context);
    try {
      // Offline, the write waits in the cache: don't hold the sheet open.
      unawaited(
        repo
            .add(kwh: kwh, cost: cost, name: _name.text)
            .catchError((Object e) => debugPrint('[sessions] $e')),
      );
      nav.pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = "Couldn't save. Try again.";
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final double kb = MediaQuery.viewInsetsOf(context).bottom;
    final double pad = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: kb),
      child: Container(
        padding: EdgeInsets.fromLTRB(20, 10, 20, 16 + (kb > 0 ? 0 : pad)),
        decoration: BoxDecoration(
          color: PbColors.sheet,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: PbColors.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Log a charge',
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: PbColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'From the charger\'s app or bill. Counts in your green impact.',
              style: PbText.bodySmall,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _Field(
                    controller: _kwh,
                    hint: '12.5',
                    suffix: 'kWh',
                    decimal: true,
                    autofocus: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Field(controller: _cost, hint: '240', prefix: '₹ '),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _Field(controller: _name, hint: 'Where (optional)', text: true),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: PbText.bodySmall.copyWith(color: PbColors.error),
              ),
            ],
            const SizedBox(height: 16),
            PbPressable(
              onTap: _busy ? null : _save,
              child: Container(
                height: 54,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: PbColors.brand,
                  borderRadius: BorderRadius.circular(PbRadii.button),
                ),
                child: Text(
                  'Save',
                  style: TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: PbColors.onBrand,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.hint,
    this.prefix,
    this.suffix,
    this.decimal = false,
    this.text = false,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String hint;
  final String? prefix;
  final String? suffix;
  final bool decimal;
  final bool text;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      maxLength: text ? 80 : null,
      keyboardType: text
          ? TextInputType.text
          : TextInputType.numberWithOptions(decimal: decimal),
      inputFormatters: text
          ? null
          : [
              FilteringTextInputFormatter.allow(
                decimal ? RegExp(r'^\d{0,3}(\.\d{0,2})?') : RegExp(r'^\d{0,5}'),
              ),
            ],
      textCapitalization: TextCapitalization.sentences,
      style: PbText.input.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: PbText.bodySmall.copyWith(fontSize: 15),
        counterText: '',
        // Always shown, not only once the field is tapped. (G1)
        prefixIcon: prefix == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(left: 18, right: 4),
                child: Text(
                  prefix!,
                  style: PbText.input.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
        prefixIconConstraints: const BoxConstraints(minWidth: 0),
        suffixText: suffix,
        filled: true,
        fillColor: PbColors.backdrop,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 18,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(PbRadii.field),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pieces

class _Segment extends StatelessWidget {
  const _Segment({
    required this.left,
    required this.right,
    required this.leftOn,
    required this.onChanged,
  });

  final String left;
  final String right;
  final bool leftOn;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget half(String t, bool on, bool value) => Semantics(
      button: true,
      selected: on,
      child: PbPressable(
        onTap: () => onChanged(value),
        child: AnimatedContainer(
          duration: PbMotion.quick,
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? PbColors.brand : Colors.transparent,
            borderRadius: BorderRadius.circular(PbRadii.chip),
          ),
          child: Text(
            t,
            style: TextStyle(
              fontFamily: PbText.family,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: on ? PbColors.onBrand : PbColors.ink,
            ),
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: PbColors.backdrop,
        borderRadius: BorderRadius.circular(PbRadii.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [half(left, leftOn, true), half(right, !leftOn, false)],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.impact,
    required this.type,
    required this.empty,
    required this.loading,
  });

  final GreenImpact impact;
  final VehicleType type;
  final bool empty;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final GreenImpact g = impact;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        color: PbColors.brandBlock,
        borderRadius: BorderRadius.circular(PbRadii.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _panelGreen.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.leaf300,
                  size: 18,
                  color: _panelGreen,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Saved vs ${ImpactRates.petrolWhat(type)}',
                  style: const TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _panelGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            loading ? '…' : inr(math.max(0, g.saved)),
            style: const TextStyle(
              fontFamily: PbText.family,
              fontSize: 40,
              height: 1.05,
              fontWeight: FontWeight.w600,
              letterSpacing: -1.2,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            empty
                ? 'Your savings show here after your first charge.'
                : 'You paid ${inr(g.paid)} for ${num1(g.kwh)} kWh. Petrol '
                      'for the same ${g.km.round()} km: ${inr(g.petrolCost)}.',
            style: PbText.bodySmall.copyWith(
              fontSize: 13.5,
              color: const Color(0xCCFFFFFF),
            ),
          ),
          if (!empty && g.petrolCost > 0) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 10,
                child: LayoutBuilder(
                  builder: (context, c) => Stack(
                    children: [
                      Container(color: const Color(0x33FFFFFF)),
                      Container(
                        width:
                            c.maxWidth *
                            (g.paid / g.petrolCost).clamp(0.0, 1.0),
                        color: _panelGreen,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              g.saved > 0
                  ? 'You spent ${(100 * g.paid / g.petrolCost).round()}% '
                        'of what petrol would cost.'
                  : 'About the same as petrol this time.',
              style: const TextStyle(
                fontFamily: PbText.family,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _panelGreen,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.impact});

  final GreenImpact impact;

  @override
  Widget build(BuildContext context) {
    final GreenImpact g = impact;
    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _Stat(
                icon: LucideIcons.zap300,
                value: num1(g.kwh),
                unit: 'kWh',
                label: 'Energy charged',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Stat(
                icon: LucideIcons.cloudOff300,
                value: num1(math.max(0, g.co2Saved)),
                unit: 'kg',
                label: 'CO₂ avoided',
                green: true,
              ),
            ),
          ],
        ),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _Stat(
                icon: LucideIcons.fuel300,
                value: num1(g.litres),
                unit: 'L',
                label: 'Petrol not burnt',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Stat(
                icon: LucideIcons.treeDeciduous300,
                value: num1(math.max(0, g.trees)),
                unit: num1(math.max(0, g.trees)) == '1' ? 'tree' : 'trees',
                label: 'Growing for a year',
                green: true,
              ),
            ),
          ],
        ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.value,
    required this.unit,
    required this.label,
    this.green = false,
  });

  final IconData icon;
  final String value;
  final String unit;
  final String label;
  final bool green;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(PbRadii.row),
        border: Border.all(color: PbColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: green ? kLeafGreen : PbColors.ink),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              text: value,
              children: [
                TextSpan(
                  text: ' $unit',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: PbColors.muted,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: PbText.family,
              fontSize: 24,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.5,
              color: PbColors.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: PbText.bodySmall.copyWith(fontSize: 12.5)),
        ],
      ),
    );
  }
}

class _Compare extends StatelessWidget {
  const _Compare({required this.impact});

  final GreenImpact impact;

  @override
  Widget build(BuildContext context) {
    final GreenImpact g = impact;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(PbRadii.row),
        border: Border.all(color: PbColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Electric vs petrol',
            style: TextStyle(
              fontFamily: PbText.family,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: PbColors.ink,
            ),
          ),
          const SizedBox(height: 12),
          _BarPair(title: 'Cost', petrol: g.petrolCost, ev: g.paid, fmt: inr),
          const SizedBox(height: 14),
          _BarPair(
            title: 'CO₂',
            petrol: g.co2Petrol,
            ev: g.co2Ev,
            fmt: (v) => '${num1(v)} kg',
          ),
        ],
      ),
    );
  }
}

class _BarPair extends StatelessWidget {
  const _BarPair({
    required this.title,
    required this.petrol,
    required this.ev,
    required this.fmt,
  });

  final String title;
  final double petrol;
  final double ev;
  final String Function(double) fmt;

  @override
  Widget build(BuildContext context) {
    final double max = math.max(petrol, ev);
    Widget bar(String who, double v, Color c) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Text(who, style: PbText.bodySmall.copyWith(fontSize: 12.5)),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, cs) => Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  height: 10,
                  width: max <= 0
                      ? 0
                      : math.max(4, cs.maxWidth * (v / max)).toDouble(),
                  decoration: BoxDecoration(
                    color: c,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 78,
            child: Text(
              fmt(v),
              textAlign: TextAlign.right,
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: PbColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontFamily: PbText.family,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: PbColors.muted,
          ),
        ),
        bar('Petrol', petrol, PbColors.ink.withAlpha(0x33)),
        bar('Electric', ev, kLeafGreen),
      ],
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.session, this.onRemove});

  final ChargeSession session;
  final VoidCallback? onRemove;

  static const List<String> _m = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final ChargeSession s = session;
    final String when = '${s.at.day} ${_m[s.at.month - 1]}';
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: onRemove,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: PbColors.line)),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: PbColors.backdrop,
                shape: BoxShape.circle,
              ),
              child: Icon(
                s.powerbunk ? LucideIcons.plugZap300 : LucideIcons.zap300,
                size: 17,
                color: PbColors.ink,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.name.isEmpty ? 'Charge' : s.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: PbColors.ink,
                    ),
                  ),
                  Text(
                    [
                      when,
                      '${num1(s.kwh)} kWh',
                      if (s.powerbunk) 'Powerbunk',
                    ].join(' · '),
                    style: PbText.bodySmall.copyWith(fontSize: 12.5),
                  ),
                ],
              ),
            ),
            Text(
              inr(s.cost.toDouble()),
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: PbColors.ink,
              ),
            ),
            if (onRemove != null)
              PbPressable(
                onTap: onRemove,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 0, 8),
                  child: Icon(LucideIcons.x300, size: 16, color: PbColors.muted),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Estimator extends StatelessWidget {
  const _Estimator({
    required this.km,
    required this.type,
    required this.price,
    required this.onKm,
  });

  final double km;
  final VehicleType type;
  final double price;
  final ValueChanged<double> onKm;

  static const List<double> _options = [500, 1000, 2000];

  @override
  Widget build(BuildContext context) {
    final GreenImpact e = GreenImpact.estimate(km, type, price);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(PbRadii.row),
        border: Border.all(color: PbColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'What a month could save',
            style: TextStyle(
              fontFamily: PbText.family,
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: PbColors.ink,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Driving electric instead of ${ImpactRates.petrolWhat(type)}, '
            'at ₹${price.round()}/kWh.',
            style: PbText.bodySmall.copyWith(fontSize: 12.5),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final double k in _options)
                PbPressable(
                  onTap: () => onKm(k),
                  child: AnimatedContainer(
                    duration: PbMotion.quick,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: km == k ? PbColors.brand : PbColors.backdrop,
                      borderRadius: BorderRadius.circular(PbRadii.chip),
                    ),
                    child: Text(
                      '${inr(k).substring(1)} km',
                      style: TextStyle(
                        fontFamily: PbText.family,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: km == k ? PbColors.onBrand : PbColors.ink,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _Big(value: inr(e.saved), label: 'saved a month'),
              ),
              Container(width: 1, height: 36, color: PbColors.line),
              const SizedBox(width: 16),
              Expanded(
                child: _Big(value: '${num1(e.co2Saved)} kg', label: 'less CO₂'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Big extends StatelessWidget {
  const _Big({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: TextStyle(
            fontFamily: PbText.family,
            fontSize: 22,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.4,
            color: kLeafGreen,
          ),
        ),
        Text(label, style: PbText.bodySmall.copyWith(fontSize: 12.5)),
      ],
    );
  }
}

class _Assumptions extends StatelessWidget {
  const _Assumptions({required this.type});

  final VehicleType type;

  @override
  Widget build(BuildContext context) {
    final String ev = num1(ImpactRates.evKmPerKwh(type));
    final String pet = num1(ImpactRates.petrolKmPerLitre(type));
    return Text(
      'How it\'s worked out: your EV does about $ev km per kWh and '
      '${ImpactRates.petrolWhat(type)} about $pet km per litre. Petrol at '
      '₹${ImpactRates.petrolPerLitre}/L (${ImpactRates.petrolNote}). '
      'Petrol gives ${ImpactRates.co2PerLitre} kg CO₂ a litre; India\'s grid '
      'about ${ImpactRates.co2PerKwh} kg a kWh. A tree takes in about '
      '${ImpactRates.co2PerTreeYear.round()} kg CO₂ a year. Powerbunk charges '
      'count once the host marks them done with the amount.',
      style: PbText.bodySmall.copyWith(fontSize: 12, height: 1.45),
    );
  }
}

class _SmallPill extends StatelessWidget {
  const _SmallPill({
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
      child: PbPressable(
        onTap: onTap,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PbRadii.chip),
            border: Border.all(color: PbColors.line, width: 1.2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: PbColors.ink),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontFamily: PbText.family,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: PbColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
