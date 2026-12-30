import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';
import 'package:powerbunkhost/widgets/pb_tip.dart';
import '../data/photo_store.dart';
import '../models/gun.dart';
import '../models/models.dart';
import '../router.dart';
import '../state/gun_actions.dart';
import '../state/registration_controller.dart';
import '../widgets/availability_editor.dart';
import '../widgets/charger_summary_card.dart';
import '../widgets/step_layout.dart';

/// Step 7: everything on one card, then send it to the team.
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key});

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewState();
}

class _ReviewState extends ConsumerState<ReviewScreen> {
  bool _sending = false;

  void _edit(String path) {
    final fromReview = ref.read(fromReviewProvider.notifier);
    fromReview.state = true;
    context.push(path).then((_) {
      if (mounted) fromReview.state = false;
    });
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    final String? problem = await ref.read(regProvider.notifier).submitNow();
    if (!mounted) return;
    if (problem == null) {
      context.go('/done');
      return;
    }
    setState(() => _sending = false);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(problem)));
  }

  String _photos(int n) => n == 0 ? 'none' : '$n';

  String _plug(Charger c) {
    if (c.cat == null) return 'Not picked yet';
    if (c.p1 == Phase1Charger.socket) {
      final int n = c.guns.length;
      return '${chargerTypeLabel(c)}${n > 1 ? ', $n sockets' : ''}';
    }
    if (c.conn.contains('idk')) return "Not sure, we'll check with you";
    final String plugs = c.conn
        .map((x) => gunConnectorLabel(c, Gun(id: '', connector: x)))
        .join(', ');
    final int n = c.guns.length;
    return '$plugs, $n ${n == 1 ? 'cable' : 'cables'}';
  }

  String _open(Availability a) => switch (a.mode) {
    AvMode.none => 'Not picked yet',
    AvMode.flex => "When you're free, drivers ask first",
    AvMode.set => availSummary(a),
  };

  @override
  Widget build(BuildContext context) {
    final Registration r = ref.watch(regProvider);
    final bool photos = ref.watch(photoStoreProvider) != null;
    final String? missing = missingFor(r, photos: photos);
    final bool canSend = missing == null && canSubmit(r);
    final bool many = r.chargers.length > 1;

    final List<Widget> rows = [
      _Row(
        label: 'Place',
        value: r.name.trim().isEmpty ? 'No name yet' : r.name.trim(),
        detail: [
          for (final String v in kVehicleTypeLabels.keys)
            if (r.vehicles.contains(v)) kVehicleTypeLabels[v]!,
        ].join(', '),
        onEdit: () => _edit('/prop'),
      ),
      if (photos)
        _Row(
          label: 'Photos',
          value:
              '${_photos(r.chargers.fold(0, (n, c) => n + c.photos.length))} '
              'of charger, ${_photos(r.parking.length)} of parking',
          onEdit: () => _edit('/photos'),
        ),
      for (var i = 0; i < r.chargers.length; i++) ...[
        _Row(
          label: many ? 'Plug, charger ${i + 1}' : 'Plug',
          value: _plug(r.chargers[i]),
          detail: r.chargers[i].serial.trim().isEmpty
              ? ''
              : 'Serial number ${r.chargers[i].serial.trim()}',
          // An unknown charger is picked again in the basics, not here.
          onEdit: r.chargers[i].p1 == Phase1Charger.unknown
              ? null
              : () => _edit('/compat/$i'),
        ),
        _Row(
          label: many ? 'Price, charger ${i + 1}' : 'Price',
          value: r.chargers[i].price == null
              ? 'Not set yet'
              : '₹${r.chargers[i].price} for 1 unit',
          onEdit: r.chargers[i].cat == null ? null : () => _edit('/price/$i'),
        ),
      ],
      _Row(
        label: 'Open',
        value: _open(r.common),
        detail: [
          for (var i = 0; i < r.chargers.length; i++)
            if (r.chargers[i].override != null)
              'Charger ${i + 1}: ${_open(r.chargers[i].override!)}',
        ].join('\n'),
        onEdit: () => _edit('/avail'),
      ),
      _Row(
        label: 'Extras',
        value: r.amenities.isEmpty
            ? 'None'
            : r.amenities.map((a) => kAmenityLabels[a] ?? a).join(', '),
        onEdit: () => _edit('/amen'),
      ),
    ];

    return StepLayout(
      step: 7,
      title: 'One last look',
      description: 'Is everything right? Then send it to us.',
      label: 'Send for review',
      loading: _sending,
      missing: missing ?? 'You already sent this. We are checking it.',
      onNext: canSend ? _send : null,
      child: Column(
        children: [
          StepCard(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: PbColors.line),
                  rows[i],
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          const PbTip(
            'We check every charger before drivers see it.',
            icon: LucideIcons.shieldCheck300,
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.value,
    required this.onEdit,
    this.detail = '',
  });

  final String label;
  final String value;
  final String detail;

  /// null = can't be changed from here.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: PbText.bodySmall),
              Text(
                value,
                style: PbText.input.copyWith(
                  fontSize: 16.5,
                  height: 1.35,
                  fontFamilyFallback: const ['Roboto', 'Noto Sans'],
                ),
              ),
              if (detail.isNotEmpty) Text(detail, style: PbText.bodySmall),
            ],
          ),
        ),
        if (onEdit != null)
          Semantics(
            button: true,
            label: 'Edit $label',
            excludeSemantics: true,
            onTap: onEdit,
            child: PbPressable(
              onTap: onEdit,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 0, 12),
                child: Text('Edit', style: PbText.link.copyWith(fontSize: 15)),
              ),
            ),
          ),
      ],
    ),
  );
}
