import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/models.dart';
import '../router.dart';
import '../state/registration_controller.dart';
import '../widgets/availability_editor.dart';

class AvailabilityScreen extends ConsumerWidget {
  const AvailabilityScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final common = ref.watch(regProvider).common;
    final ctrl = ref.read(regProvider.notifier);
    return AvailabilityLayout(title: 'Availability', desc: 'When can drivers use your charger?',
        enabled: common.mode != AvMode.none, next: () => goAvail(context, ref),
        child: Column(children: [
          _Option(icon: Icons.calendar_month_outlined, title: 'Set days and time', sub: "Choose the days and time you're available.", selected: common.mode == AvMode.set, onTap: () => ctrl.setAvailability(common.copyWith(mode: AvMode.set))),
          const SizedBox(height: 14),
          _Option(icon: Icons.bolt_outlined, title: 'Be flexible', sub: "No fixed hours. Drivers send a request and you say yes when you're free.", selected: common.mode == AvMode.flex, onTap: () => ctrl.setAvailability(common.copyWith(mode: AvMode.flex))),
        ]));
  }
}
class _Option extends StatelessWidget {
  final IconData icon;
  final String title, sub;
  final bool selected;
  final VoidCallback onTap;
  const _Option({required this.icon, required this.title, required this.sub, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(selected: selected, button: true, child: Material(
      color: selected ? avTint : PbColors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: selected ? avPurple : avBorder, width: 1.5)),
      clipBehavior: Clip.antiAlias, child: InkWell(onTap: onTap, child: Container(constraints: const BoxConstraints(minHeight: 116), padding: const EdgeInsets.all(14), child: Row(children: [
    Container(width: 48, height: 48, decoration: BoxDecoration(color: selected ? PbColors.line : PbColors.backdrop, borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: selected ? avPurple : avMuted, size: 28)),
    const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: avText(15, weight: FontWeight.w600)), const SizedBox(height: 4), Text(sub, style: avText(12, color: avMuted))])),
    const SizedBox(width: 8), Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked, color: selected ? avPurple : avMuted, size: 21),
  ])))));
}
