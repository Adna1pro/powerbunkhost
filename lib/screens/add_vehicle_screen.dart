import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/screens/phone_login_page.dart';
import 'package:powerbunkhost/services/vehicle_repository.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_header.dart';
import 'package:powerbunkhost/widgets/brand_badge.dart';
import 'package:powerbunkhost/widgets/vehicle_art.dart';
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
/// Each step is one row that scrolls sideways (logos and drawings, so
/// nobody has to read a list), with "See all" for the full grid.
class AddVehicleScreen extends StatefulWidget {
  const AddVehicleScreen({super.key});

  @override
  State<AddVehicleScreen> createState() => _AddVehicleScreenState();
}

class _AddVehicleScreenState extends State<AddVehicleScreen> {
  static const String _other = 'Other';
  static const int _rowBrands = 14;

  final TextEditingController _query = TextEditingController();
  final TextEditingController _customBrand = TextEditingController();
  final TextEditingController _customModel = TextEditingController();
  final GlobalKey _specKey = GlobalKey();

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

  void _pickModel(String m) {
    setState(() {
      _model = m;
      if (!_plugsEdited) {
        _plugs = m == _other
            ? _defaultPlugs(_type)
            : modelsOf(_type, _brand!).firstWhere((e) => e.model == m).plugs;
      }
    });
    _revealSpecs();
  }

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
    _revealSpecs();
  }

  /// Scrolls the spec card into view once it is laid out.
  void _revealSpecs() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? c = _specKey.currentContext;
      if (c != null && c.mounted) {
        Scrollable.ensureVisible(
          c,
          duration: PbMotion.card,
          curve: PbMotion.curve,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        );
      }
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

  Future<void> _allBrands() async {
    final String? b = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SeeAllSheet<String>(
        title: '${_type.label} brands',
        items: [...brandsOf(_type)]
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())),
        columns: 4,
        label: (b) => b,
        selected: (b) => b == _brand,
        tile: (b, on) => _BrandTile(brand: b, selected: on, wide: true),
      ),
    );
    if (b != null && mounted) _pickBrand(b);
  }

  Future<void> _allModels() async {
    final EvModel? m = await showModalBottomSheet<EvModel>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SeeAllSheet<EvModel>(
        title: '$_brand models',
        items: modelsOf(_type, _brand!),
        columns: 2,
        label: (m) => '${m.model} ${m.aliases.join(' ')}',
        selected: (m) => m.model == _model,
        tile: (m, on) => _ModelCard(model: m, selected: on, wide: true),
      ),
    );
    if (m != null && mounted) _pickModel(m.model);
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
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 4),
              child: _SearchField(
                controller: _query,
                onChanged: (_) => setState(() {}),
              ),
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.only(bottom: 24),
                children: q.isNotEmpty ? _results(q) : _pickers(),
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
      return const [
        Padding(
          padding: EdgeInsets.fromLTRB(24, 20, 24, 0),
          child: Text(
            'No match. Clear the search, pick the type, and choose Other '
            'to type it in.',
            style: PbText.bodySmall,
          ),
        ),
      ];
    }
    return [
      const SizedBox(height: 4),
      for (final EvModel m in hits.take(60))
        InkWell(
          onTap: () => _pickFromSearch(m),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            child: Row(
              children: [
                BrandBadge(brand: m.brand, size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PbText.input.copyWith(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        [
                          m.type.label,
                          if (m.specLine.isNotEmpty) m.specLine,
                          if (m.discontinued) 'no longer sold',
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PbText.bodySmall.copyWith(fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                VehicleGlyph(body: m.shape, size: 30, color: PbColors.muted),
              ],
            ),
          ),
        ),
    ];
  }

  List<Widget> _pickers() {
    final List<String> allBrands = brandsOf(_type);
    // The row shows the popular brands; a brand picked in "See all" comes
    // to the front so it stays in view.
    final List<String> rowBrands = [
      if (_brand != null && _brand != _other) _brand!,
      for (final String b in allBrands.take(_rowBrands))
        if (b != _brand) b,
    ];
    final List<EvModel> models = (_brand == null || _brand == _other)
        ? const []
        : modelsOf(_type, _brand!);
    final EvModel? picked =
        (_model != null && _model != _other && _brand != _other)
        ? findModel(_brand!, _model!)
        : null;
    return [
      const _Head('Type'),
      SizedBox(
        height: 92,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          children: [
            for (final VehicleType t in VehicleType.values)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _TypeTile(
                  type: t,
                  selected: t == _type,
                  onTap: () => _pickType(t),
                ),
              ),
          ],
        ),
      ),
      _Head(
        'Brand',
        action: allBrands.length > _rowBrands
            ? 'See all ${allBrands.length}'
            : null,
        onAction: _allBrands,
      ),
      SizedBox(
        height: 92,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            for (final String b in rowBrands)
              _Tap(
                onTap: () => _pickBrand(b),
                child: _BrandTile(brand: b, selected: b == _brand),
              ),
            if (allBrands.length > _rowBrands)
              _Tap(
                onTap: _allBrands,
                child: const _IconTile(icon: LucideIcons.grid2X2, label: 'All'),
              ),
            _Tap(
              onTap: () => _pickBrand(_other),
              child: _IconTile(
                icon: LucideIcons.plus,
                label: _other,
                selected: _brand == _other,
              ),
            ),
          ],
        ),
      ),
      if (_brand == null)
        const Padding(
          padding: EdgeInsets.fromLTRB(28, 18, 24, 0),
          child: Text(
            'Pick a brand to see its models, or search above.',
            style: PbText.bodySmall,
          ),
        ),
      if (_brand == _other)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          child: _TextBox(
            controller: _customBrand,
            hint: 'Brand, e.g. Tata',
            onChanged: (_) => setState(() {}),
          ),
        ),
      if (_brand != null) ...[
        _Head(
          'Model',
          action: models.length > 2 ? 'See all ${models.length}' : null,
          onAction: _allModels,
        ),
        if (_brand != _other)
          SizedBox(
            height: 128,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              children: [
                for (final EvModel m in models)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: _Tap(
                      onTap: () => _pickModel(m.model),
                      child: _ModelCard(model: m, selected: m.model == _model),
                    ),
                  ),
                _Tap(
                  onTap: () => _pickModel(_other),
                  child: _OtherModelCard(selected: _model == _other),
                ),
              ],
            ),
          ),
        if (_model == _other)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: _TextBox(
              controller: _customModel,
              hint: 'Model, e.g. Nexon EV',
              onChanged: (_) => setState(() {}),
            ),
          ),
      ],
      if (picked != null)
        Padding(
          key: _specKey,
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
          child: EvSpecCard(model: picked),
        ),
      if (_model != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
          child: _PlugsBox(plugs: _plugs, onChange: _editPlugs),
        ),
    ];
  }
}

// ---------------------------------------------------------------------------
// Picker pieces

class _Head extends StatelessWidget {
  const _Head(this.text, {this.action, this.onAction});

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 20, 16, 8),
      child: Row(
        children: [
          Expanded(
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
          ),
          if (action != null)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onAction,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: [
                    Text(
                      action!,
                      style: const TextStyle(
                        fontFamily: PbText.family,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: PbColors.ink,
                      ),
                    ),
                    const Icon(
                      LucideIcons.chevronRight,
                      size: 16,
                      color: PbColors.ink,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Tap extends StatelessWidget {
  const _Tap({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: child,
  );
}

class _TypeTile extends StatelessWidget {
  const _TypeTile({
    required this.type,
    required this.selected,
    required this.onTap,
  });

  final VehicleType type;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color fg = selected ? PbColors.white : PbColors.ink;
    return Semantics(
      button: true,
      selected: selected,
      label: type.label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: PbMotion.quick,
          width: 79, // all four fit a 390 pt screen
          decoration: BoxDecoration(
            color: selected ? PbColors.ink : PbColors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? PbColors.ink : PbColors.line),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              VehicleGlyph(body: type.defaultBody, size: 36, color: fg),
              const SizedBox(height: 4),
              // Side padding + scale down: labels never touch the edges.
              // (V5)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    type.label,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Logo over name. [wide] = grid cell in "See all" (two-line names).
class _BrandTile extends StatelessWidget {
  const _BrandTile({
    required this.brand,
    required this.selected,
    this.wide = false,
  });

  final String brand;
  final bool selected;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: wide ? null : 76,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BrandBadge(brand: brand, size: 54, selected: selected),
          const SizedBox(height: 6),
          Text(
            brand,
            maxLines: wide ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: PbText.family,
              fontSize: 12,
              height: 1.2,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: PbColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile({
    required this.icon,
    required this.label,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 76,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: selected ? PbColors.ink : PbColors.backdrop,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 22,
              color: selected ? PbColors.white : PbColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              fontFamily: PbText.family,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: PbColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Drawing, name and the two numbers that tell versions apart.
class _ModelCard extends StatelessWidget {
  const _ModelCard({
    required this.model,
    required this.selected,
    this.wide = false,
  });

  final EvModel model;
  final bool selected;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final EvModel m = model;
    final Color fg = selected ? PbColors.white : PbColors.ink;
    final Color sub = selected ? const Color(0xB3FFFFFF) : PbColors.muted;
    final String spec = [
      if (m.batteries.isNotEmpty) m.batteryLabel,
      if (m.rangeKm != null) '${m.rangeKm} km',
    ].join(' · ');
    return Semantics(
      button: true,
      selected: selected,
      label: m.name,
      child: AnimatedContainer(
        duration: PbMotion.quick,
        width: wide ? null : 136,
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(
          color: selected ? PbColors.ink : PbColors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? PbColors.ink : PbColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                VehicleGlyph(body: m.shape, size: 34, color: fg),
                const Spacer(),
                if (m.discontinued)
                  Text(
                    'Old',
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: sub,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              m.model,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 14,
                height: 1.2,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
            if (spec.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                spec,
                maxLines: 2, // specs no longer cut off (V4)
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: PbText.family,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: sub,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OtherModelCard extends StatelessWidget {
  const _OtherModelCard({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 104,
      decoration: BoxDecoration(
        color: selected ? PbColors.ink : PbColors.backdrop,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            LucideIcons.plus,
            size: 22,
            color: selected ? PbColors.white : PbColors.ink,
          ),
          const SizedBox(height: 6),
          Text(
            'Other',
            style: TextStyle(
              fontFamily: PbText.family,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: selected ? PbColors.white : PbColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-height grid of every brand or model, with a filter box. Closes
/// with the one tapped.
class _SeeAllSheet<T> extends StatefulWidget {
  const _SeeAllSheet({
    required this.title,
    required this.items,
    required this.columns,
    required this.label,
    required this.selected,
    required this.tile,
  });

  final String title;
  final List<T> items;
  final int columns;
  final String Function(T) label;
  final bool Function(T) selected;
  final Widget Function(T item, bool selected) tile;

  @override
  State<_SeeAllSheet<T>> createState() => _SeeAllSheetState<T>();
}

class _SeeAllSheetState<T> extends State<_SeeAllSheet<T>> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final String q = _q.trim().toLowerCase();
    final List<T> items = q.isEmpty
        ? widget.items
        : widget.items
              .where((i) => widget.label(i).toLowerCase().contains(q))
              .toList();
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.9,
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
            padding: const EdgeInsets.fromLTRB(24, 14, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: PbColors.ink,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(LucideIcons.x, size: 20),
                ),
              ],
            ),
          ),
          if (widget.items.length > 8)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: TextField(
                onChanged: (v) => setState(() => _q = v),
                style: PbText.input.copyWith(fontSize: 15),
                decoration: InputDecoration(
                  hintText: 'Filter',
                  hintStyle: PbText.bodySmall.copyWith(fontSize: 15),
                  prefixIcon: const Icon(LucideIcons.search, size: 18),
                  filled: true,
                  fillColor: PbColors.backdrop,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(PbRadii.chip),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: widget.columns,
                mainAxisSpacing: 12,
                crossAxisSpacing: 10,
                mainAxisExtent: widget.columns > 2 ? 96 : 128,
              ),
              itemCount: items.length,
              itemBuilder: (context, i) {
                final T it = items[i];
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).pop(it),
                  child: widget.tile(it, widget.selected(it)),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

IconData vehicleIcon(VehicleType t) => switch (t) {
  VehicleType.twoWheeler => LucideIcons.scooter,
  VehicleType.threeWheeler => LucideIcons.carTaxiFront,
  VehicleType.car => LucideIcons.car,
  VehicleType.commercial => LucideIcons.truck,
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
        hintText: 'Search any EV, e.g. Nexon, Ather, Treo',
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
