import 'package:flutter/material.dart';
import 'package:powerbunkhost/p2/features/phase2/data/photo_store.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/p2/core/config/charger_config.dart';
import 'package:powerbunkhost/p2/features/phase2/models/gun.dart';
import 'package:powerbunkhost/p2/features/phase2/models/models.dart' as p2;
import 'package:powerbunkhost/services/charger_repository.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// Quick changes for a live charger. Pops 'details' when the host wants
/// the bigger change (reopen Phase 2).
class ManageChargerSheet extends StatefulWidget {
  const ManageChargerSheet({
    super.key,
    required this.charger,
    required this.name,
    required this.repo,
    required this.uid,
  });

  final Charger charger;
  final String name;
  final ChargerRepository repo;
  final String uid;

  @override
  State<ManageChargerSheet> createState() => _ManageChargerSheetState();
}

class _ManageChargerSheetState extends State<ManageChargerSheet> {
  late bool _live = widget.charger.live;
  List<Gun> _guns = const [];
  p2.ChargerCat? _cat;
  int? _price;
  int? _savedPrice;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  static const Map<String, String> _names = {
    'type1': 'Type 1',
    'type2': 'Type 2',
    'ccs2': 'CCS2',
    'chademo': 'CHAdeMO',
    'gbt': 'GB/T DC',
    'socket': 'Socket',
    'other': 'Other',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await widget.repo.loadDetails(widget.uid, widget.charger.id);
      final list = (d['chargers'] as List?) ?? const [];
      final Map<String, dynamic> c = list.isEmpty
          ? <String, dynamic>{}
          : Map<String, dynamic>.from(list[0] as Map);
      if (!mounted) return;
      setState(() {
        _guns = [
          for (final g in (c['guns'] as List? ?? const []))
            Gun.fromJson(Map<String, dynamic>.from(g as Map)),
        ];
        _cat = p2.ChargerCat.values
            .where((e) => e.name == c['cat'])
            .firstOrNull;
        _price = _savedPrice = (c['price'] as num?)?.toInt();
        _loading = false;
      });
    } catch (e) {
      debugPrint('Loading charger details failed: $e');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = "Couldn't load your charger details.";
      });
    }
  }

  Future<void> _run(Future<void> Function() f) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await f();
    } catch (e) {
      debugPrint('Saving failed: $e');
      _error = "Couldn't save. Check your connection and try again.";
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _savePrice() => _run(() async {
    final int price = _price!;
    await widget.repo.setPrice(widget.uid, widget.charger.id, price);
    _savedPrice = price;
  });

  /// A new price is saved on the way out. When that fails the sheet stays
  /// open and says so.
  Future<void> _done() async {
    if (_price != null && _price != _savedPrice) {
      await _savePrice();
      if (_error != null) return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  Widget _switch(bool value, ValueChanged<bool>? onChanged) => Switch(
    value: value,
    onChanged: onChanged,
    thumbColor: WidgetStatePropertyAll(PbColors.white),
    trackColor: WidgetStateProperty.resolveWith((s) =>
    s.contains(WidgetState.selected)
        ? PbColors.blue
        : PbColors.faint),
  );

  Widget _box(Widget child) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    decoration: BoxDecoration(
      color: PbColors.white,
      borderRadius: BorderRadius.circular(PbRadii.field),
      border: Border.all(color: PbColors.line),
    ),
    child: child,
  );

  static TextStyle get _h => TextStyle(
    fontFamily: PbText.family,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: PbColors.indigo,
  );

  @override
  Widget build(BuildContext context) {
    final p2.ChargerCat? cat = _cat;
    final int? price = _price;
    final bool canEdit = !_busy && !_loading;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: PbColors.line,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text('Manage charger', style: PbText.cardTitle),
              const SizedBox(height: 4),
              Text(widget.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PbText.bodySmall),
              const SizedBox(height: 18),
              _box(Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Live for drivers', style: _h),
                        const SizedBox(height: 2),
                        Text(
                            _live
                                ? 'Drivers can find this charger.'
                                : 'Paused. Drivers cannot find it.',
                            style: PbText.bodySmall),
                      ]),
                ),
                _switch(
                  _live,
                  canEdit
                      ? (v) => _run(() async {
                    await widget.repo
                        .setLive(widget.uid, widget.charger.id, v);
                    _live = v;
                  })
                      : null,
                ),
              ])),
              if (_loading)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: PbColors.blue),
                    ),
                  ),
                ),
              if (_guns.isNotEmpty)
                _box(Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Guns', style: _h),
                      const SizedBox(height: 4),
                      for (final Gun g in _guns)
                        Row(children: [
                          Expanded(
                            child: Text(
                                'Gun ${g.id} · ${_names[g.connector] ?? g.connector}',
                                style: PbText.body),
                          ),
                          Text(g.inService ? 'In service' : 'Out of service',
                              style: PbText.bodySmall),
                          _switch(
                            g.inService,
                            canEdit
                                ? (v) => _run(() async {
                              await widget.repo.setGunInService(
                                  widget.uid,
                                  widget.charger.id,
                                  g.id,
                                  v);
                              _guns = [
                                for (final x in _guns)
                                  x.id == g.id
                                      ? x.copyWith(inService: v)
                                      : x,
                              ];
                            })
                                : null,
                          ),
                        ]),
                    ])),
              if (cat != null && price != null)
                Builder(builder: (context) {
                  final spec = ChargerConfig.of(cat);
                  return _box(Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Price per kWh', style: _h),
                        const SizedBox(height: 4),
                        Row(children: [
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline),
                            color: PbColors.blue,
                            onPressed: canEdit && price > spec.min
                                ? () => setState(() => _price = price - 1)
                                : null,
                          ),
                          Text('₹$price',
                              style: TextStyle(
                                  fontFamily: PbText.family,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w600,
                                  color: PbColors.indigo)),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline),
                            color: PbColors.blue,
                            onPressed: canEdit && price < spec.max
                                ? () => setState(() => _price = price + 1)
                                : null,
                          ),
                          const Spacer(),
                          if (price != _savedPrice)
                            TextButton(
                              onPressed: canEdit ? _savePrice : null,
                              child: Text('Save price',
                                  style: PbText.link),
                            ),
                        ]),
                        Text('Allowed: ₹${spec.min} to ₹${spec.max}',
                            style: PbText.bodySmall),
                      ]));
                }),
              if (_error != null) ...[
                Text(_error!, style: PbText.message),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 4),
              Center(
                child: PbPressable(
                  onTap: () => Navigator.of(context).pop('details'),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text('Change connectors${kHostPhotos ? ', photos' : ''} or other details',
                        style: PbText.link),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              PbButton(
                  label: 'Done',
                  loading: _busy && _price != _savedPrice,
                  onPressed: _done),
            ],
          ),
        ),
      ),
    );
  }
}
