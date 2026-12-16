import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/screens/add_vehicle_screen.dart';
import 'package:powerbunkhost/services/vehicle_repository.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_confirm_dialog.dart';
import 'package:powerbunkhost/widgets/pb_header.dart';
import 'package:provider/provider.dart';

/// Profile → My vehicles. The active one filters the map.
class VehiclesScreen extends StatelessWidget {
  const VehiclesScreen({super.key});

  Future<void> _run(BuildContext context, Future<void> Function() job) async {
    try {
      await job();
    } catch (e) {
      debugPrint('[vehicles] $e');
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Couldn't update. Check your connection."),
        ),
      );
    }
  }

  Future<void> _remove(BuildContext context, Vehicle v) async {
    final VehicleRepository repo = context.read<VehicleRepository>();
    final bool ok = await showPbConfirm(
      context,
      title: 'Remove ${v.name}?',
      message: 'You can add it again anytime.',
      confirmLabel: 'Remove',
    );
    if (ok && context.mounted) await _run(context, () => repo.remove(v.id));
  }

  @override
  Widget build(BuildContext context) {
    final VehicleRepository repo = context.read<VehicleRepository>();
    return Scaffold(
      backgroundColor: PbColors.cream,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: PbHeader(
                onBack: () => Navigator.of(context).maybePop(),
                center: const Text('My vehicles', style: PbText.cardTitle),
              ),
            ),
            Expanded(
              child: StreamBuilder<List<Vehicle>>(
                stream: repo.watch(),
                builder: (context, snap) {
                  if (snap.hasError) {
                    return const Center(
                      child: Text(
                        "Couldn't load your vehicles.",
                        style: PbText.body,
                      ),
                    );
                  }
                  if (!snap.hasData) {
                    return const Center(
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
                  final List<Vehicle> list = snap.data!;
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    children: [
                      Text(
                        list.isEmpty
                            ? 'Add your EV and the map shows only chargers '
                                  'with plugs that fit it.'
                            : 'The active vehicle decides which plugs the map '
                                  'shows. Switch anytime from the map.',
                        style: PbText.body,
                      ),
                      const SizedBox(height: 16),
                      for (final Vehicle v in list) ...[
                        _VehicleCard(
                          vehicle: v,
                          onActivate: () =>
                              _run(context, () => repo.setActive(v.id)),
                          onRemove: () => _remove(context, v),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: PbSpace.footer,
              child: PbButton(
                label: 'Add a vehicle',
                icon: LucideIcons.plus,
                color: PbColors.ink,
                onPressed: () => openAddVehicle(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({
    required this.vehicle,
    required this.onActivate,
    required this.onRemove,
  });

  final Vehicle vehicle;
  final VoidCallback onActivate;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final Vehicle v = vehicle;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(PbRadii.field),
        border: Border.all(
          color: v.active ? PbColors.ink : PbColors.line,
          width: v.active ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: PbColors.backdrop,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(vehicleIcon(v.type), size: 22, color: PbColors.ink),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      v.name,
                      style: PbText.input.copyWith(fontSize: 16),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      [
                        v.type.label,
                        if (findModel(v.brand, v.model)?.specLine
                            case final String s when s.isNotEmpty)
                          s,
                      ].join(' · '),
                      style: PbText.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (v.active)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Text('Active', style: PbText.chip),
                )
              else
                TextButton(
                  onPressed: onActivate,
                  child: Text(
                    'Set active',
                    style: PbText.chip.copyWith(color: PbColors.ink),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final String p in v.plugs)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: PbColors.backdrop,
                          borderRadius: BorderRadius.circular(PbRadii.chip),
                        ),
                        child: Text(plugLabel(p), style: PbText.chip),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove ${v.name}',
                onPressed: onRemove,
                icon: const Icon(
                  LucideIcons.trash2,
                  size: 18,
                  color: PbColors.muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
