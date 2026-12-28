import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../models/models.dart';
import '../router.dart';
import '../state/registration_controller.dart';
import '../widgets/availability_editor.dart';

class DoneScreen extends ConsumerWidget {
  const DoneScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final submitted = ref.watch(regProvider).status == RegStatus.finalReview;
    return Scaffold(backgroundColor: PbColors.white, body: SafeArea(child: Column(children: [
      SizedBox(height: 56, child: Center(child: Text('Powerbunk', style: avText(20, weight: FontWeight.w600)))),
      Expanded(child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(children: [
        Container(width: 120, height: 120, decoration: BoxDecoration(color: avTint, shape: BoxShape.circle), alignment: Alignment.center, child: CircleAvatar(radius: 43, backgroundColor: avPurple, child: Icon(submitted ? Icons.check_rounded : Icons.info_outline, color: PbColors.onBrand, size: 48))),
        const SizedBox(height: 28), Text(submitted ? 'You’re all set!' : 'Submission status', textAlign: TextAlign.center, style: avText(26, weight: FontWeight.w600)), const SizedBox(height: 10),
        Text(submitted ? 'Your registration has been marked for verification.' : 'Your registration is not currently pending verification.', textAlign: TextAlign.center, style: avText(14, color: avMuted)), const SizedBox(height: 28),
        if (submitted) Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: avTint, borderRadius: BorderRadius.circular(12)), child: Column(children: [
          _item(Icons.schedule, 'In review', 'Powerbunk is checking the details. Your charger goes Live once it is approved.'), Divider(height: 26, color: avBorder),
          _item(Icons.notifications_none, 'Approval updates', 'Check your registration status for approval updates.'),
        ])),
      ])))),
      Padding(padding: const EdgeInsets.fromLTRB(18,10,18,16), child: AvailabilityAction(label: submitted ? 'Back to my chargers' : 'Back to review', onPressed: () => submitted ? ref.read(exitProvider)() : context.go('/review'))),
    ])));
  }
  Widget _item(IconData icon, String title, String subtitle) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: avPurple), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: avText(14, weight: FontWeight.w600)), const SizedBox(height: 4), Text(subtitle, style: avText(12, color: avMuted))]))]);
}
