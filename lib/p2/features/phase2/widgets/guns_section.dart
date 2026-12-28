import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/p2/core/theme/tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/gun.dart';
import '../models/models.dart';
import '../state/gun_actions.dart';
import '../state/registration_controller.dart';

Color get _ink => Tk.text;
Color get _muted => Tk.text2;
Color get _purple => Tk.primary;
Color get _border => Tk.border;
Color get _tint => Tk.surface2;
TextStyle _t(double s, {FontWeight w = FontWeight.w400, Color? c}) =>
    TextStyle(fontFamily: 'PlusJakartaSans', fontSize: s, fontWeight: w, color: c ?? _ink);

/// Guns (add, connector, in service) and the manufacturer serial.
class GunsSection extends ConsumerWidget {
  const GunsSection({super.key, required this.index});
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chargers = ref.watch(regProvider).chargers;
    if (index >= chargers.length) return const SizedBox.shrink();
    final Charger c = chargers[index];
    if (c.cat == null) return const SizedBox.shrink();
    final ctrl = ref.read(regProvider.notifier);
    final List<String> wanted = wantedConnectors(c);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 24),
      if (c.guns.isNotEmpty) ...[
        Text('Guns', style: _t(16, w: FontWeight.w600)),
        Text('Add up to $maxGuns guns on this charger.',
            style: _t(12, c: _muted)),
        const SizedBox(height: 12),
        for (final Gun g in c.guns)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: g.inService ? PbColors.white : PbColors.backdrop,
              border: Border.all(color: _border),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Text('Gun ${g.id} · ${gunConnectorLabel(c, g)}',
                        style: _t(14, w: FontWeight.w600))),
                if (c.guns.where((x) => x.connector == g.connector).length > 1)
                  IconButton(
                    tooltip: 'Remove gun',
                    icon: Icon(Icons.delete_outline, color: _muted),
                    onPressed: () => ctrl.removeGun(index, g.id),
                  ),
              ]),
              if (wanted.length > 1) ...[
                const SizedBox(height: 4),
                Wrap(spacing: 8, children: [
                  for (final String w in wanted)
                    ChoiceChip(
                      label: Text(
                          gunConnectorLabel(c, Gun(id: g.id, connector: w)),
                          style: _t(12)),
                      selected: g.connector == w,
                      selectedColor: _tint,
                      side: BorderSide(
                          color: g.connector == w ? _purple : _border),
                      onSelected: (_) =>
                          ctrl.setGunConnector(index, g.id, w),
                    ),
                ]),
              ],
              const SizedBox(height: 6),
              Row(children: [
                Expanded(
                    child: Text(
                        g.inService ? 'In service' : 'Out of service',
                        style: _t(13, c: _muted))),
                Switch(
                  value: g.inService,
                  thumbColor: WidgetStatePropertyAll(PbColors.white),
                  trackColor: WidgetStateProperty.resolveWith((s) =>
                  s.contains(WidgetState.selected)
                      ? _purple
                      : PbColors.faint),
                  onChanged: (_) => ctrl.toggleGunService(index, g.id),
                ),
              ]),
            ]),
          ),
        if (c.guns.length < maxGuns && wanted.isNotEmpty)
          OutlinedButton.icon(
            onPressed: () => ctrl.addGun(index),
            icon: Icon(Icons.add, color: _purple),
            label: Text('Add gun', style: _t(13, w: FontWeight.w500, c: _purple)),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
              side: BorderSide(color: _purple),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        const SizedBox(height: 20),
      ],
      // Says Required or Optional, so a grey Continue isn't a mystery. (H2)
      Text(serialRequired(c) ? 'Manufacturer serial number (required)' : 'Serial number (optional)',
          style: _t(16, w: FontWeight.w600)),
      const SizedBox(height: 8),
      TextFormField(
        key: ValueKey('serial_${c.id}'),
        initialValue: c.serial,
        onChanged: (v) => ctrl.setSerial(index, v),
        maxLength: 40,
        textCapitalization: TextCapitalization.characters,
        style: _t(13),
        decoration: InputDecoration(
          hintText: 'Printed on the charger label',
          hintStyle: _t(12, c: _muted),
          filled: true,
          fillColor: PbColors.white,
          contentPadding: const EdgeInsets.all(14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: _border)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: _purple, width: 1.5)),
        ),
      ),
    ]);
  }
}