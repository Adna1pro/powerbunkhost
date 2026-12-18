import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../router.dart';
import '../state/registration_controller.dart';
import '../widgets/availability_editor.dart';

class UnknownScreen extends ConsumerWidget {
  final int index;
  const UnknownScreen({super.key, required this.index});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: PbColors.white,
    appBar: AppBar(),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('We’ll help identify it',
                style: avText(24, weight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text(
              'Charger ${index + 1} stays marked as pending. It must be identified before final submission.',
              style: avText(14, color: avMuted),
            ),
            const Spacer(),
            AvailabilityAction(
              label: 'Continue',
              onPressed: () {
                ref.read(regProvider.notifier).markSeen(index);
                goCompat(context, ref, index + 1);
              },
            ),
          ],
        ),
      ),
    ),
  );
}