import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../router.dart';
import '../widgets/availability_editor.dart';
import '../widgets/customise_availability.dart';

class FlexibleScreen extends ConsumerStatefulWidget {
  const FlexibleScreen({super.key});

  @override
  ConsumerState<FlexibleScreen> createState() => _FlexibleScreenState();
}

class _FlexibleScreenState extends ConsumerState<FlexibleScreen> {
  // Preview only: actual online status is controlled after approval.
  bool _previewOnline = true;

  @override
  Widget build(BuildContext context) => AvailabilityLayout(
    title: 'Be flexible',
    desc: 'Keep your charger ready and go live whenever you want after approval.',
    next: () => leave(context, ref, '/amen'),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: avTint, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Go Live', style: avText(16, weight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('Available after approval', style: avText(12, color: avMuted)),
          ])),
          Semantics(label: 'Go Live preview', child: Switch(
            value: _previewOnline,
            activeThumbColor: PbColors.white,
            activeTrackColor: PbColors.brand,
            inactiveThumbColor: PbColors.white,
            inactiveTrackColor: PbColors.faint,
            onChanged: (value) => setState(() => _previewOnline = value),
          )),
        ]),
      ),
      const SizedBox(height: 24),
      for (final benefit in const [
        'No fixed days or time.',
        'Go live whenever you’re ready.',
        'You’re in control, always.',
      ])
        Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Icon(Icons.check_circle, color: avPurple, size: 24),
            const SizedBox(width: 12),
            Expanded(child: Text(benefit, style: avText(14))),
          ]),
        ),
      const SizedBox(height: 8),
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Image.asset(
            'assets/images/flexible_charging.png',
            width: double.infinity,
            height: 170,
            fit: BoxFit.contain,
            semanticLabel: 'Electric car connected to a charging station',
            errorBuilder: (context, error, stackTrace) =>
            const SizedBox.shrink(),
          ),
        ),
      ),
      const SizedBox(height: 16),
      const CustomiseList(),
    ]),
  );
}
