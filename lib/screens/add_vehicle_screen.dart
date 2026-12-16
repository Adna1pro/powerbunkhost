import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/screens/phone_login_page.dart';
import 'package:powerbunkhost/services/vehicle_repository.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_header.dart';
import 'package:provider/provider.dart';

/// Asks for the phone number first (vehicles need an account), then opens
/// "Add a vehicle". True when a vehicle was saved.
Future<bool> openAddVehicle(BuildContext context) async {
  final bool ok = await requirePhone(
    context,
    reason:
        'Verify your mobile number to save your vehicles. '
        'The map then shows only chargers that fit.',
  );
  if (!ok || !context.mounted) return false;
  final bool? saved = await Navigator.of(
    context,
  ).push<bool>(MaterialPageRoute(builder: (_) => const AddVehicleScreen()));
  return saved == true;
}

/// Type → brand → model on one screen; plugs fill in by themselves.
class AddVehicleScreen extends StatefulWidget {
  const AddVehicleScreen({super.key});

  @override
  State<AddVehicleScreen> createState() => _AddVehicleScreenState();
}

class _AddVehicleScreenState extends State<AddVehicleScreen> {
  static const String _other = 'Other';

  final TextEditingController _query = TextEditingController();
  final TextEditingController _customBrand = TextEditingController();
  final TextEditingController _customModel = TextEditingController();

  VehicleType _type = VehicleType.car;
  String? _brand; // a catalog brand, _other, or null
  String? _model; // a catalog model, _other, or null
  List<String> _plugs = const [];
  bool _plugsEdited = false;
  bool _saving = false;

  @override
  void dispose() {
    _query.dispose();
    _customBrand.dispose();
    _customModel.dispose();
    super.dispose();
  }

  List<String> _defaultPlugs(VehicleType t) =>
      t == VehicleType.car ? const [kCcs2, kType2] : const [kThreePin];

  void _pickType(VehicleType t) => setState(() {
    _type = t;
    _brand = null;
    _model = null;
    _plugs = const [];
    _plugsEdited = false;
  });

  void _pickBrand(String b) => setState(() {
    _brand = b;
    _model = b == _other ? _other : null;
    _plugs = b == _other ? _defaultPlugs(_type) : const [];
    _plugsEdited = false;
  });

  void _pickModel(String m) => setState(() {
    _model = m;
    if (!_plugsEdited) {
      _plugs = m == _other
          ? _defaultPlugs(_type)
          : modelsOf(_type, _brand!).firstWhere((e) => e.model == m).plugs;
    }
  });

  void _pickFromSearch(EvModel m) {
    FocusScope.of(context).unfocus();
    setState(() {
      _query.clear();
      _type = m.type;
      _brand = m.brand;
      _model = m.model;
      _plugs = m.plugs;
      _plugsEdited = false;
    });
  }

  String get _brandName =>
      _brand == _other ? _customBrand.text.trim() : (_brand ?? '');
  String get _modelName =>
      _model == _other ? _customModel.text.trim() : (_model ?? '');

  bool get _canSave =>
      !_saving &&
      _brandName.isNotEmpty &&
      _modelName.isNotEmpty &&
      _plugs.isNotEmpty;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await context.read<VehicleRepository>().add(
        type: _type,
        brand: _brandName,
        model: _modelName,
        plugs: _plugs,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      debugPrint('[vehicles] add failed: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Couldn't save the vehicle. Check your connection."),
        ),
      );
    }
  }

  Future<void> _editPlugs() async {
    final List<String>? picked = await showModalBottomSheet<List<String>>(
      context: context,
      backgroundColor: PbColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PbRadii.sheetTop),
        ),
      ),
      builder: (_) => _PlugSheet(initial: _plugs),
    );
    if (picked != null && mounted) {
      setState(() {
        _plugs = picked;
        _plugsEdited = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final String q = _query.text.trim();
    return Scaffold(
      backgroundColor: PbColors.cream,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: PbHeader(
                onBack: () => Navigator.of(context).maybePop(),
                center: const Text('Add a vehicle', style: PbText.cardTitle),
              ),
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                children: [
                  _SearchField(
                    controller: _query,
                    onChanged: (_) => setState(() {}),
                  ),
                  if (q.isNotEmpty) ..._results(q) else ..._pickers(),
                ],
              ),
            ),
            if (q.isEmpty)
              Padding(
                padding: PbSpace.footer,
                child: PbButton(
                  label: 'Save vehicle',
                  color: PbColors.ink,
                  loading: _saving,
                  onPressed: _canSave ? _save : null,
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _results(String q) {
    final List<EvModel> hits = searchCatalog(q);
    if (hits.isEmpty) {
      return [
        const SizedBox(height: 20),
        const Text(
          'No match. Clear the search and pick Other to type it in.',
          style: PbText.bodySmall,
        ),
      ];
    }
    return [
      const SizedBox(height: 8),
      for (final EvModel m in hits)
        InkWell(
          onTap: () => _pickFromSearch(m),
          borderRadius: BorderRadius.circular(PbRadii.field),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Row(
              children: [
                Icon(_iconOf(m.type), size: 20, color: PbColors.ink),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.name, style: PbText.input.copyWith(fontSize: 16)),
                      Text(
                        [
                          m.type.label,
                          if (m.specLine.isNotEmpty)
                            m.specLine
                          else
                            m.plugs.join(', '),
                          if (m.discontinued) 'no longer sold',
                        ].join(' · '),
                        style: PbText.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }

  List<Widget> _pickers() {
    final List<String> brands = [...brandsOf(_type), _other];
    final List<EvModel> models = (_brand == null || _brand == _other)
        ? const []
        : modelsOf(_type, _brand!);
    return [
      const _Heading('Type'),
      _Choices(
        options: [for (final VehicleType t in VehicleType.values) t.label],
        selected: _type.label,
        onPick: (l) =>
            _pickType(VehicleType.values.firstWhere((t) => t.label == l)),
      ),
      const _Heading('Brand'),
      _Choices(options: brands, selected: _brand, onPick: _pickBrand),
      if (_brand == _other) ...[
        const SizedBox(height: 12),
        _TextBox(
          controller: _customBrand,
          hint: 'Brand, e.g. Tata',
          onChanged: (_) => setState(() {}),
        ),
      ],
      if (_brand != null) ...[
        const _Heading('Model'),
        if (_brand != _other)
          _Choices(
            options: [for (final EvModel m in models) m.model, _other],
            selected: _model,
            onPick: _pickModel,
          ),
        if (_model == _other) ...[
          const SizedBox(height: 12),
          _TextBox(
            controller: _customModel,
            hint: 'Model, e.g. Nexon EV',
            onChanged: (_) => setState(() {}),
          ),
        ],
      ],
      if (_model != null && _model != _other && _brand != _other)
        if (findModel(_brand!, _model!) case final EvModel m) ...[
          const SizedBox(height: 20),
          EvSpecCard(model: m),
        ],
      if (_model != null) ...[
        const SizedBox(height: 16),
        _PlugsBox(plugs: _plugs, onChange: _editPlugs),
      ],
    ];
  }
}

IconData _iconOf(VehicleType t) => vehicleIcon(t);

IconData vehicleIcon(VehicleType t) => switch (t) {
  VehicleType.twoWheeler => LucideIcons.scooter,
  VehicleType.threeWheeler => LucideIcons.carTaxiFront,
  VehicleType.car => LucideIcons.car,
};

/// "₹14.54 lakh", "₹1.2 crore", "₹72,000".
String priceLabel(int p) {
  String trim(double v) {
    final String s = v.toStringAsFixed(2);
    return s.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  if (p >= 10000000) return '₹${trim(p / 10000000)} crore';
  if (p >= 100000) return '₹${trim(p / 100000)} lakh';
  final String d = p.toString();
  return d.length <= 3
      ? '₹$d'
      : '₹${d.substring(0, d.length - 3)},${d.substring(d.length - 3)}';
}

/// What the catalog knows about a model: battery, range, charging, year.
class EvSpecCard extends StatelessWidget {
  const EvSpecCard({super.key, required this.model});

  final EvModel model;

  static String _kw(double v) => v < 1
      ? '${(v * 1000).round()} W'
      : v == v.roundToDouble()
      ? '${v.round()} kW'
      : '${v.toStringAsFixed(1)} kW';

  @override
  Widget build(BuildContext context) {
    final EvModel m = model;
    final bool car = m.type == VehicleType.car;
    final List<(IconData, String, String)> facts = [
      if (m.batteries.isNotEmpty)
        (LucideIcons.batteryCharging, 'Battery', m.batteryLabel),
      if (m.rangeKm != null)
        (LucideIcons.route, 'Range', 'Up to ${m.rangeKm} km'),
      if (m.dcKw != null)
        (LucideIcons.zap, 'Fast charge', 'DC up to ${_kw(m.dcKw!)}')
      else if (car && !m.plugs.contains(kCcs2))
        (LucideIcons.zap, 'Fast charge', 'AC only'),
      if (m.acKw != null)
        (
          LucideIcons.plug,
          car ? 'AC charging' : 'Home charger',
          'Up to ${_kw(m.acKw!)}',
        ),
      if (m.topKmh != null)
        (LucideIcons.gauge, 'Top speed', '${m.topKmh} km/h'),
      if (m.year != null) (LucideIcons.calendar, 'Latest version', '${m.year}'),
      if (m.priceFrom != null)
        (LucideIcons.indianRupee, 'Price from', priceLabel(m.priceFrom!)),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(PbRadii.field),
        border: Border.all(color: PbColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  m.name,
                  style: PbText.input.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (m.discontinued)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(PbRadii.chip),
                    border: Border.all(color: PbColors.line),
                  ),
                  child: const Text(
                    'No longer sold',
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: PbColors.muted,
                    ),
                  ),
                ),
            ],
          ),
          if (facts.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Specs not published yet.', style: PbText.bodySmall),
            )
          else ...[
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, c) => Wrap(
                runSpacing: 12,
                children: [
                  for (final (IconData i, String k, String v) in facts)
                    SizedBox(
                      width: c.maxWidth / 2,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(i, size: 17, color: PbColors.ink),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  k,
                                  style: PbText.bodySmall.copyWith(
                                    fontSize: 12,
                                  ),
                                ),
                                Text(
                                  v,
                                  style: const TextStyle(
                                    fontFamily: PbText.family,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: PbColors.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'Specs from evindia.online, cardekho.com and autocarindia.com. Check your '
            'vehicle\'s manual for the exact version.',
            style: PbText.bodySmall.copyWith(fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 10, left: 4),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontFamily: PbText.family,
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
          color: PbColors.muted,
        ),
      ),
    );
  }
}

/// Wrap of pill buttons; one can be selected.
class _Choices extends StatelessWidget {
  const _Choices({
    required this.options,
    required this.selected,
    required this.onPick,
  });

  final List<String> options;
  final String? selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final String o in options)
          Semantics(
            selected: o == selected,
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onPick(o),
              child: AnimatedContainer(
                duration: PbMotion.quick,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: o == selected ? PbColors.ink : PbColors.white,
                  borderRadius: BorderRadius.circular(PbRadii.chip),
                  border: Border.all(
                    color: o == selected ? PbColors.ink : PbColors.line,
                    width: 1.5,
                  ),
                ),
                child: Text(
                  o,
                  style: TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: o == selected ? PbColors.white : PbColors.ink,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: PbText.input.copyWith(fontSize: 16),
      decoration: InputDecoration(
        hintText: 'Search, e.g. Nexon, Ather',
        hintStyle: PbText.input.copyWith(
          fontSize: 16,
          color: PbColors.muted,
          fontWeight: FontWeight.w500,
        ),
        prefixIcon: const Icon(LucideIcons.search, size: 20),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear',
                icon: const Icon(LucideIcons.x, size: 20),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              ),
        filled: true,
        fillColor: PbColors.backdrop,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(PbRadii.chip),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class _TextBox extends StatelessWidget {
  const _TextBox({
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(PbRadii.field),
      borderSide: BorderSide(color: c, width: w),
    );
    return TextField(
      controller: controller,
      onChanged: onChanged,
      maxLength: 40,
      textCapitalization: TextCapitalization.words,
      style: PbText.input,
      decoration: InputDecoration(
        counterText: '',
        hintText: hint,
        hintStyle: PbText.input.copyWith(
          color: PbColors.muted,
          fontWeight: FontWeight.w500,
        ),
        filled: true,
        fillColor: PbColors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 18,
        ),
        enabledBorder: border(PbColors.line),
        focusedBorder: border(PbColors.ink, 2),
      ),
    );
  }
}

/// "Plugs: CCS2 · DC, Type 2 · AC   Change"
class _PlugsBox extends StatelessWidget {
  const _PlugsBox({required this.plugs, required this.onChange});

  final List<String> plugs;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
      decoration: BoxDecoration(
        color: PbColors.backdrop,
        borderRadius: BorderRadius.circular(PbRadii.field),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.plug, size: 20, color: PbColors.ink),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              plugs.isEmpty
                  ? 'Pick at least one plug'
                  : plugs.map(plugLabel).join(', '),
              style: PbText.input.copyWith(fontSize: 15),
            ),
          ),
          TextButton(
            onPressed: onChange,
            child: Text(
              'Change',
              style: PbText.link.copyWith(decoration: TextDecoration.none),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlugSheet extends StatefulWidget {
  const _PlugSheet({required this.initial});

  final List<String> initial;

  @override
  State<_PlugSheet> createState() => _PlugSheetState();
}

class _PlugSheetState extends State<_PlugSheet> {
  late final Set<String> _on = {...widget.initial};

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Plugs on your vehicle', style: PbText.cardTitle),
            const SizedBox(height: 4),
            const Text(
              'Check the charging port or the owner\'s manual.',
              style: PbText.bodySmall,
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final String p in kAllPlugs)
                  FilterChip(
                    label: Text(plugLabel(p)),
                    selected: _on.contains(p),
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      fontFamily: PbText.family,
                      fontWeight: FontWeight.w700,
                      color: _on.contains(p) ? PbColors.white : PbColors.ink,
                    ),
                    selectedColor: PbColors.ink,
                    backgroundColor: PbColors.white,
                    side: BorderSide(
                      color: _on.contains(p) ? PbColors.ink : PbColors.line,
                    ),
                    shape: const StadiumBorder(),
                    onSelected: (v) => setState(() {
                      v ? _on.add(p) : _on.remove(p);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            PbButton(
              label: 'Done',
              color: PbColors.ink,
              onPressed: _on.isEmpty
                  ? null
                  : () => Navigator.of(context).pop([
                      for (final String p in kAllPlugs)
                        if (_on.contains(p)) p,
                    ]),
            ),
          ],
        ),
      ),
    );
  }
}
