import 'dart:io';
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/config/charger_config.dart';
import '../models/models.dart';
import '../router.dart';
import '../state/gun_actions.dart';
import '../state/registration_controller.dart';
import '../widgets/availability_editor.dart';
import '../widgets/review_section.dart';

class ReviewScreen extends ConsumerWidget {
  const ReviewScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(regProvider);
    final canSubmit = ready(r) && (r.status == RegStatus.draft || r.status == RegStatus.corrections || r.status == RegStatus.p1Approved);
    void edit(String path) {
      ref.read(fromReviewProvider.notifier).state = true;
      context.push(path).then((_) { if (context.mounted) ref.read(fromReviewProvider.notifier).state = false; });
    }
    Widget line(String value) => Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(value, style: avText(13, color: avMuted)));
    Widget section(String title, IconData icon, Widget child, [String? path]) => Padding(padding: const EdgeInsets.only(bottom: 12), child: ReviewSection(title: title, icon: icon, onEdit: path == null ? null : () => edit(path), child: child));
    const vehicles = kVehicleTypeLabels; // same words as step 1 (H14)
    const amenities = {'wifi':'Wi-Fi','washroom':'Restroom','waiting':'Waiting Area','snacks':'Food & Drinks','water':'Drinking water','covered':'Covered parking','restaurant':'Restaurant','cctv':'CCTV','wheelchair':'Wheelchair access','outdoor':'Outdoor seating'};
    const connectors = {'type1':'Type 1','type2':'Type 2','ccs2':'CCS2','chademo':'CHAdeMO','gbt':'GB/T DC','other':'Other','idk':'Needs verification'};
    String schedule(Availability a) => a.mode == AvMode.flex ? 'Flexible availability' : a.mode == AvMode.none ? 'Not set' : availSummary(a);

    Future<void> submit() async {
      final ok = await ref.read(regProvider.notifier).submitNow();
      if (!context.mounted) return;
      if (ok) {
        context.go('/done');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Couldn't submit. Check your connection and try again.")));
      }
    }

    return Scaffold(backgroundColor: PbColors.white, body: SafeArea(child: Column(children: [
      SizedBox(height: 56, child: Stack(alignment: Alignment.center, children: [Text('Powerbunk', style: avText(20, weight: FontWeight.w600)), Align(alignment: Alignment.centerLeft, child: IconButton(tooltip: 'Back', icon: const Icon(Icons.arrow_back), onPressed: () { if (context.canPop()) context.pop(); }))])),
      Divider(height: 1, color: avBorder),
      Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Step 7 of 7', style: avText(12, color: avMuted)), const SizedBox(height: 7),
        LinearProgressIndicator(value: 1, minHeight: 5, color: avInk, backgroundColor: avBorder), const SizedBox(height: 20),
        Text('Review & Submit', style: avText(24, weight: FontWeight.w600)), const SizedBox(height: 6), line('Make sure everything looks right before submitting.'), const SizedBox(height: 16),
        section('Property details', Icons.home_outlined, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [line(r.name.isEmpty ? 'Not entered' : r.name), line(r.vehicles.map((v) => vehicles[v] ?? v).join(' · '))]), '/prop'),
        section('Charging space photos', Icons.photo_library_outlined, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (var i=0;i<r.chargers.length;i++) ...[line('Charger ${i+1}'), _Photos(r.chargers[i].photos), const SizedBox(height: 10)], line('Parking area'), _Photos(r.parking)]), '/photos'),
        for (var i=0;i<r.chargers.length;i++) ...[
          section('Charger ${i+1} details', Icons.power_outlined, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [line(r.chargers[i].cat == null ? 'Identification pending' : ChargerConfig.of(r.chargers[i].cat!).label), if (r.chargers[i].cat != null) line('Reference power: ${ChargerConfig.of(r.chargers[i].cat!).power}'), if (r.chargers[i].conn.isNotEmpty) line(r.chargers[i].conn.map((v) => v == 'other' && r.chargers[i].otherConnector.trim().isNotEmpty ? 'Other: ${r.chargers[i].otherConnector.trim()}' : (connectors[v] ?? v)).join(' · ')), if (r.chargers[i].cat == null) line('Charger must be identified before final submission.'), // Guns and serial sit inside this charger's card. (H7)
            if (r.chargers[i].guns.isNotEmpty) line('Guns: ${r.chargers[i].guns.map((g) => '${g.id} ${gunConnectorLabel(r.chargers[i], g)}${g.inService ? '' : ' (out of service)'}').join(' · ')}'), if (r.chargers[i].serial.trim().isNotEmpty) line('Serial: ${r.chargers[i].serial.trim()}')]), r.chargers[i].p1 == Phase1Charger.unknown ? null : '/compat/$i'),
          section('Charger ${i+1} price', Icons.currency_rupee, line(r.chargers[i].price == null ? 'Price pending' : '₹${r.chargers[i].price} · Provisional price'), r.chargers[i].cat == null ? null : '/price/$i'),
        ],
        section('Availability', Icons.calendar_month_outlined, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [line(schedule(r.common)), for (var i=0;i<r.chargers.length;i++) if (r.chargers[i].override != null) line('Charger ${i+1}: ${schedule(r.chargers[i].override!)}')]), '/avail'),
        section('Amenities', Icons.weekend_outlined, line(r.amenities.isEmpty ? 'None selected' : r.amenities.map((v) => amenities[v] ?? v).join(' · ')), '/amen'),
        Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: avTint, borderRadius: BorderRadius.circular(12)), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(Icons.verified_user_outlined, color: avPurple), const SizedBox(width: 10), Expanded(child: line('Your details must be verified before your charger becomes available to drivers.'))])),
        if (!canSubmit) Padding(padding: const EdgeInsets.only(top: 12), child: line('Submission is unavailable. Complete all required details, valid prices and photo uploads, and ensure registration is eligible for submission.')),
      ]))),
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
        child: AvailabilityAction(
          label: 'Submit for verification',
          enabled: canSubmit,
          onPressed: submit,
        ),
      ),
    ])));
  }
}
class _Photos extends StatelessWidget {
  final List<Photo> photos;
  const _Photos(this.photos);
  @override
  Widget build(BuildContext context) => photos.isEmpty ? Text('No photos added', style: avText(12, color: avMuted)) : Wrap(spacing: 8, runSpacing: 8, children: [for (final p in photos) SizedBox(width: 76, child: Column(children: [ClipRRect(borderRadius: BorderRadius.circular(8), child: p.path.startsWith('http://') || p.path.startsWith('https://') ? Image.network(p.path, width: 76, height: 68, fit: BoxFit.cover, errorBuilder: (_,__,___) => _fallback()) : Image.file(File(p.path), width: 76, height: 68, fit: BoxFit.cover, errorBuilder: (_,__,___) => _fallback())), if (p.state != PhotoState.ok) Text(p.state == PhotoState.failed ? 'Failed' : 'Uploading', style: avText(10, color: avMuted))]))]);
  Widget _fallback() => Container(width: 76, height: 68, color: avTint, child: Icon(Icons.broken_image_outlined, color: avMuted));
}