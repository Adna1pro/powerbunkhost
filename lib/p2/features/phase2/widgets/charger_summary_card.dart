// lib/features/phase2/widgets/charger_summary_card.dart  (REPLACES module 1 version)
import 'package:flutter/material.dart';
import '../../../core/assets/asset_registry.dart';
import '../../../core/config/charger_config.dart';
import '../../../core/theme/tokens.dart';
import '../models/models.dart';

String chargerTypeLabel(Charger c) {
  if (c.cat != null) return ChargerConfig.of(c.cat!).label;
  return switch (c.p1) {
    Phase1Charger.socket => 'Socket',
    Phase1Charger.portable => 'Portable EV Charger',
    Phase1Charger.wallbox => 'AC Wallbox',
    Phase1Charger.acfast => 'AC Fast Charger',
    Phase1Charger.dc => 'DC Charger',
    Phase1Charger.unknown => 'Unidentified charger',
  };
}

String chargerImageKey(Charger c) => switch (c.p1) {
  Phase1Charger.socket => c.cat == ChargerCat.socket16a ? 'sock_16a' : 'sock_6a',
  Phase1Charger.portable => 'charger_portable',
  Phase1Charger.wallbox => 'charger_wallbox',
  Phase1Charger.acfast => 'charger_acfast',
  Phase1Charger.dc => 'charger_dc',
  Phase1Charger.unknown => 'unknown_charger',
};

class ChargerSummaryCard extends StatelessWidget {
  final Charger charger;
  final Widget? trailing;
  final VoidCallback? onTap;
  /// When [chip] is set the card uses the "intro" layout (image + name + chip).
  final String? chip;
  final int? number; // show "· Charger N" when several chargers

  const ChargerSummaryCard({
    super.key,
    required this.charger,
    this.trailing,
    this.onTap,
    this.chip,
    this.number,
  });

  @override
  Widget build(BuildContext context) {
    final c = charger;
    final box = BoxDecoration(
      color: Tk.surface,
      borderRadius: BorderRadius.circular(Tk.rCard),
      border: Border.all(color: Tk.border, width: 1),
    );

    if (chip != null) {
      final name = chargerTypeLabel(c) + (number != null ? ' · Charger $number' : '');
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: box,
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 84,
              height: 64,
              child: AssetRegistry.image(chargerImageKey(c), width: 84, height: 64),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: Ts.cardTitle),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Tk.purple.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(Tk.rPill),
                ),
                child: Text(chip!,
                    style: Ts.hint.copyWith(color: Tk.purple, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        ]),
      );
    }

    final spec = c.cat == null ? null : ChargerConfig.of(c.cat!);
    final parts = <String>[
      spec?.power ?? 'Awaiting identification',
      if (c.photos.isNotEmpty)
        '${c.photos.length} photo${c.photos.length == 1 ? '' : 's'}',
      if (c.price != null) '₹${c.price}/kWh',
    ];
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: box,
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Tk.purple.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.ev_station_outlined, color: Tk.purple),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(spec?.label ?? 'Unidentified charger', style: Ts.cardTitle),
              Text(parts.join(' · '), style: Ts.hint),
            ]),
          ),
          if (trailing != null) trailing!,
        ]),
      ),
    );
  }
}