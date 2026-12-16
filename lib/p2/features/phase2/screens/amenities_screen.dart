import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../router.dart';
import '../state/registration_controller.dart';
import '../widgets/availability_editor.dart';

class _A {
  final String id, title;
  final IconData icon;
  const _A(this.id, this.title, this.icon);
}
const _main = [
  _A('washroom', 'Restroom', Icons.wc),
  _A('snacks', 'Food & Drinks', Icons.local_cafe_outlined),
  _A('waiting', 'Waiting Area', Icons.weekend_outlined),
  _A('wifi', 'Wi-Fi', Icons.wifi),
];
const _extras = [
  _A('water', 'Drinking water', Icons.water_drop_outlined),
  _A('covered', 'Covered parking', Icons.garage_outlined),
  _A('restaurant', 'Restaurant', Icons.restaurant_outlined),
  _A('cctv', 'CCTV', Icons.videocam_outlined),
  _A('wheelchair', 'Wheelchair access', Icons.accessible),
  _A('outdoor', 'Outdoor seating', Icons.deck_outlined),
];

class AmenitiesScreen extends ConsumerWidget {
  const AmenitiesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reg = ref.watch(regProvider);
    final ctrl = ref.read(regProvider.notifier);
    final extras = [
      ..._extras.where((a) => reg.amenities.contains(a.id)),
      for (final id in reg.amenities)
        if (![..._main, ..._extras].any((a) => a.id == id))
          _A(id, id, Icons.add_circle_outline),
    ];
    return _AmenitiesLayout(title: 'Add Amenities',
        desc: 'What facilities are available for drivers?',
        next: () => leave(context, ref, '/review'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Optional · Select all that apply', style: avText(13, color: avMuted)),
          const SizedBox(height: 16),
          for (var i = 0; i < _main.length; i += 2) ...[
            IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var j = i; j < i + 2; j++) ...[
                if (j > i) const SizedBox(width: 12),
                Expanded(child: _tile(_main[j], reg.amenities.contains(_main[j].id), () => ctrl.toggleAmenity(_main[j].id))),
              ],
            ])),
            const SizedBox(height: 12),
          ],
          Material(color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: avBorder)),
              child: InkWell(borderRadius: BorderRadius.circular(12), onTap: () => _openMore(context),
                  child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
                    const Icon(Icons.add_circle_outline, color: avPurple, size: 28),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Add or edit amenities', style: avText(14, weight: FontWeight.w500)),
                      Text('More facilities at your location', style: avText(12, color: avMuted)),
                    ])),
                    const Icon(Icons.chevron_right, color: avPurple),
                  ])))),
          if (extras.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 6, children: [for (final a in extras) Chip(
              label: Text(a.title, style: avText(12, color: avPurple)), backgroundColor: avTint,
              side: const BorderSide(color: avBorder), deleteIcon: const Icon(Icons.close, size: 18, color: avPurple),
              onDeleted: () => ctrl.toggleAmenity(a.id),
            )]),
          ],
          const SizedBox(height: 12),
          Text('${reg.amenities.length} ${reg.amenities.length == 1 ? 'amenity' : 'amenities'} selected', style: avText(12, color: avMuted)),
        ]));
  }
  Widget _tile(_A a, bool selected, VoidCallback tap) => Semantics(selected: selected, button: true,
      child: Material(color: selected ? avTint : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: selected ? avPurple : avBorder, width: 1.5)),
          child: InkWell(borderRadius: BorderRadius.circular(12), onTap: tap,
              child: Padding(padding: const EdgeInsets.all(12), child: Column(children: [
                Align(alignment: Alignment.centerRight, child: Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked, size: 20, color: selected ? avPurple : avMuted)),
                const SizedBox(height: 4),
                Icon(a.icon, size: 38, color: selected ? avPurple : avInk),
                const SizedBox(height: 12),
                Text(a.title, textAlign: TextAlign.center, style: avText(14, weight: FontWeight.w500)),
                const SizedBox(height: 4),
              ])))));

  void _openMore(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const _MoreAmenitiesSheet(),
    );
  }
}

class _MoreAmenitiesSheet extends ConsumerStatefulWidget {
  const _MoreAmenitiesSheet();
  @override
  ConsumerState<_MoreAmenitiesSheet> createState() => _MoreAmenitiesSheetState();
}

class _MoreAmenitiesSheetState extends ConsumerState<_MoreAmenitiesSheet> {
  final _text = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _add() {
    final value = _text.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (value.isEmpty) return;
    // Short, real words only; the team reviews custom amenities before
    // drivers see them. (H10)
    if (value.length < 3 || !RegExp(r'[A-Za-z]{2}').hasMatch(value)) {
      setState(() => _error = 'Use at least 3 letters, like "Tea stall".');
      return;
    }
    final existing = ref.read(regProvider).amenities;
    final reserved = [..._main, ..._extras].expand((a) => [a.id, a.title]);
    if ([...existing, ...reserved].any((s) => s.toLowerCase() == value.toLowerCase())) {
      setState(() => _error = 'This amenity already exists.');
      return;
    }
    ref.read(regProvider.notifier).toggleAmenity(value);
    _text.clear();
    setState(() => _error = null);
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final reg = ref.watch(regProvider);
    final ctrl = ref.read(regProvider.notifier);
    final custom = reg.amenities.where((id) => ![..._main, ..._extras].any((a) => a.id == id));
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(child: FractionallySizedBox(heightFactor: .90,
        child: Column(children: [
          const SizedBox(height: 12),
          Container(width: 32, height: 4, decoration: BoxDecoration(color: avBorder, borderRadius: BorderRadius.circular(4))),
          Padding(padding: const EdgeInsets.all(18), child: Align(alignment: Alignment.centerLeft, child: Text('More amenities', style: avText(20, weight: FontWeight.w600)))),
          Expanded(child: ListView(padding: const EdgeInsets.symmetric(horizontal: 18), children: [
            for (final a in _extras) CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: reg.amenities.contains(a.id), activeColor: avPurple,
              secondary: Icon(a.icon, color: avPurple), title: Text(a.title, style: avText(14)),
              onChanged: (_) => ctrl.toggleAmenity(a.id),
            ),
            const Divider(color: avBorder),
            const SizedBox(height: 12),
            Text('Add your own amenity', style: avText(14, weight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('Powerbunk checks these before drivers see them.', style: avText(12, color: avMuted)),
            const SizedBox(height: 8),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: TextField(
                controller: _text,
                maxLength: 30,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _add(),
                onChanged: (_) => setState(() => _error = null),
                style: avText(13),
                decoration: InputDecoration(
                  hintText: 'Enter amenity name', hintStyle: avText(12, color: avMuted),
                  errorText: _error, counterText: '',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: avBorder)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: avPurple, width: 1.5)),
                ),
              )),
              const SizedBox(width: 8),
              SizedBox(height: 52, child: OutlinedButton(
                onPressed: _text.text.trim().isEmpty ? null : _add,
                style: OutlinedButton.styleFrom(foregroundColor: avPurple, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: Text('+ Add', style: avText(13, color: avPurple)),
              )),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 6, children: [
              for (final a in custom) Chip(
                label: Text(a, style: avText(12, color: avPurple)),
                backgroundColor: avTint,
                onDeleted: () => ctrl.toggleAmenity(a),
              ),
            ]),
          ])),
          Padding(padding: const EdgeInsets.all(18), child: AvailabilityAction(label: 'Done', onPressed: () => Navigator.pop(context))),
        ]),
      )),
    );
  }
}

class _AmenitiesLayout extends StatelessWidget {
  final String title, desc;
  final Widget child;
  final bool enabled;
  final VoidCallback next;
  const _AmenitiesLayout({required this.title, required this.desc, required this.child, required this.next}) : enabled = true;
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: Colors.white,
      body: SafeArea(child: Column(children: [
        SizedBox(height: 56, child: Stack(alignment: Alignment.center, children: [
          Text('Powerbunk', style: avText(20, weight: FontWeight.w600)),
          Align(alignment: Alignment.centerLeft, child: IconButton(tooltip: 'Back', icon: const Icon(Icons.arrow_back, color: avInk), onPressed: () { if (context.canPop()) context.pop(); })),
        ])),
        const Divider(height: 1, color: avBorder),
        Expanded(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(18, 14, 18, 20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Step 6 of 7', style: avText(12, color: avMuted)),
          const SizedBox(height: 7),
          ClipRRect(borderRadius: BorderRadius.circular(5), child: const LinearProgressIndicator(value: 6/7, minHeight: 5, backgroundColor: Color(0xFFE5E5E5), color: avInk)),
          const SizedBox(height: 20), Text(title, style: avText(24, weight: FontWeight.w600).copyWith(height: 1.25)),
          const SizedBox(height: 6), Text(desc, style: avText(13, color: avMuted)),
          const SizedBox(height: 20), child,
        ]))),
        Padding(padding: const EdgeInsets.fromLTRB(18, 10, 18, 16), child: AvailabilityAction(label: 'Continue', enabled: enabled, onPressed: next)),
      ])));
}
