// lib/features/phase2/screens/property_details_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/assets/asset_registry.dart';
import '../models/models.dart' show kVehicleTypeLabels;
import '../router.dart';
import '../state/registration_controller.dart';

class _V {
  final String id, label, asset;
  const _V(this.id, this.label, this.asset);
}
final _vehicles = [
  _V('2w', kVehicleTypeLabels['2w']!, 'vehicle_2w'),
  _V('3w', kVehicleTypeLabels['3w']!, 'vehicle_3w'),
  _V('4w', kVehicleTypeLabels['4w']!, 'vehicle_4w'),
  _V('van', kVehicleTypeLabels['van']!, 'vehicle_van'),
  _V('truck', kVehicleTypeLabels['truck']!, 'vehicle_truck'),
  _V('bus', kVehicleTypeLabels['bus']!, 'vehicle_bus'),
];
const _ink = Color(0xFF0A0A0A);
const _muted = Color(0xFF666666);
const _border = Color(0xFFDADADA);
const _purple = Color(0xFF0A0A0A);
TextStyle _type(double size, {FontWeight weight = FontWeight.w400, Color color = _ink}) =>
    TextStyle(fontFamily: 'PlusJakartaSans', fontSize: size, fontWeight: weight, color: color);

class PropertyDetailsScreen extends ConsumerStatefulWidget {
  const PropertyDetailsScreen({super.key});
  @override
  ConsumerState<PropertyDetailsScreen> createState() => _State();
}
class _State extends ConsumerState<PropertyDetailsScreen> {
  late final TextEditingController _ctl = TextEditingController(text: ref.read(regProvider).name);
  final _vehicleKey = GlobalKey();
  final _scroll = ScrollController();
  final _focus = FocusNode();
  Future<void> _finishName() async {
    _focus.unfocus();
    if (_ctl.text.trim().isEmpty) return;
    // Wait for the keyboard to finish closing before measuring the grid.
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted || _focus.hasFocus) return;
    final target = _vehicleKey.currentContext;
    if (target != null) {
      await Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 350), curve: Curves.easeInOut, alignment: 0);
    }
  }
  @override
  void dispose() { _ctl.dispose(); _scroll.dispose(); _focus.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final reg = ref.watch(regProvider);
    final items = _vehicles;
    final ctrl = ref.read(regProvider.notifier);
    final ok = reg.name.trim().isNotEmpty && reg.vehicles.isNotEmpty;
    final outline = OutlineInputBorder(borderRadius: BorderRadius.circular(11), borderSide: const BorderSide(color: _border));
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(child: Column(children: [
        SizedBox(height: 56, child: Stack(alignment: Alignment.center, children: [
          Text('Powerbunk', style: _type(20, weight: FontWeight.w600)),
          Align(alignment: Alignment.centerLeft, child: IconButton(tooltip: 'Back', icon: const Icon(Icons.arrow_back, color: _ink), onPressed: () { if (context.canPop()) context.pop(); })),
        ])),
        const Divider(height: 1, color: Color(0xFFE5E5E5)),
        Expanded(child: SingleChildScrollView(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Step 1 of 7', style: _type(12, color: _muted)),
            const SizedBox(height: 7),
            ClipRRect(borderRadius: BorderRadius.circular(5), child: const LinearProgressIndicator(value: 1/7, minHeight: 5, backgroundColor: Color(0xFFE5E5E5), color: _ink)),
            const SizedBox(height: 20),
            Text('Property Details', style: _type(26, weight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('Tell us a little about your charging space.', style: _type(14, color: _muted)),
            const SizedBox(height: 28),
            Text('Property Name *', style: _type(15, weight: FontWeight.w500)),
            const SizedBox(height: 8),
            TextField(controller: _ctl, focusNode: _focus, onSubmitted: (_) => _finishName(), onChanged: ctrl.setName, textInputAction: TextInputAction.done, textCapitalization: TextCapitalization.words, style: _type(14), decoration: InputDecoration(
              hintText: 'Enter your property name', hintStyle: _type(14, color: _muted), filled: true, fillColor: Colors.white, isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15), border: outline, enabledBorder: outline, focusedBorder: outline.copyWith(borderSide: const BorderSide(color: _ink, width: 1.5)),
            )),
            const SizedBox(height: 28),
            Text('Which vehicles can park here?', key: _vehicleKey, style: _type(16, weight: FontWeight.w500)),
            const SizedBox(height: 4),
            Text('Select all that apply.', style: _type(13, color: _muted)),
            const SizedBox(height: 12),
            GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: items.length, gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, mainAxisExtent: 116), itemBuilder: (_, i) {
              final v = items[i];
              return _VehicleCard(vehicle: v, selected: reg.vehicles.contains(v.id), onTap: () => ctrl.toggleVehicle(v.id));
            }),
            const SizedBox(height: 10),
            Text('${reg.vehicles.length} vehicle ${reg.vehicles.length == 1 ? 'type' : 'types'} selected', style: _type(12, color: _muted)),
          ]),
        )),
        Padding(padding: const EdgeInsets.fromLTRB(18, 10, 18, 16), child: Semantics(button: true, enabled: ok, child: Container(
          height: 52, width: double.infinity,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: ok ? null : const Color(0xFFB0B3BB), gradient: ok ? const LinearGradient(colors: [Color(0xFF0A0A0A), Color(0xFF0A0A0A), Color(0xFF0A0A0A)]) : null),
          child: Material(color: Colors.transparent, borderRadius: BorderRadius.circular(12), clipBehavior: Clip.antiAlias, child: InkWell(onTap: ok ? () { ctrl.markDraft(); leave(context, ref, '/photos'); } : null, child: Center(child: Text('Continue', style: _type(16, weight: FontWeight.w500, color: Colors.white))))),
        ))),
      ])),
    );
  }
}
class _VehicleCard extends StatelessWidget {
  final _V vehicle;
  final bool selected;
  final VoidCallback onTap;
  const _VehicleCard({required this.vehicle, required this.selected, required this.onTap});
  IconData _fallback(String id) => switch (id) {
    '2w' => Icons.two_wheeler,
    '3w' => Icons.electric_rickshaw,
    '4w' => Icons.directions_car,
    'van' => Icons.airport_shuttle,
    'truck' => Icons.local_shipping,
    _ => Icons.directions_bus,
  };
  @override
  Widget build(BuildContext context) => Semantics(button: true, selected: selected, child: Material(
    color: selected ? const Color(0xFFF4F4F4) : Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: selected ? _purple : _border, width: selected ? 1.5 : 1)),
    clipBehavior: Clip.antiAlias,
    child: InkWell(onTap: onTap, child: Padding(padding: const EdgeInsets.all(10), child: Column(children: [
      Align(alignment: Alignment.centerRight, child: Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked, color: selected ? _purple : _border, size: 20)),
      Expanded(child: Center(child: Image.asset(AssetRegistry.path(vehicle.asset), fit: BoxFit.contain, errorBuilder: (_, __, ___) => Icon(_fallback(vehicle.id), size: 40, color: selected ? _purple : _muted)))),
      const SizedBox(height: 8),
      Text(vehicle.label, textAlign: TextAlign.center, style: _type(12, weight: FontWeight.w500)),
    ]))),
  ));
}
