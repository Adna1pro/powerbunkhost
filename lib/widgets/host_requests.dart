import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:url_launcher/url_launcher.dart';

/// What the host did with a request.
enum HostAnswer { accept, decline, done }

/// A request on the host screen: who, which charger, when, and the buttons
/// for the next step (Accept / Decline, then Call / Done).
class HostRequestTile extends StatelessWidget {
  const HostRequestTile({
    super.key,
    required this.request,
    required this.onAnswer,
  });

  final ChargeRequest request;
  final void Function(ChargeRequest, HostAnswer) onAnswer;

  @override
  Widget build(BuildContext context) {
    final ChargeRequest r = request;
    final bool pending = r.status == RequestStatus.pending;
    final String who = r.driverName.isEmpty ? 'A driver' : r.driverName;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: PbColors.white,
        borderRadius: BorderRadius.circular(PbRadii.field),
        border: Border.all(
          color: pending ? PbColors.ink : PbColors.line,
          width: pending ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  pending ? '$who wants to charge' : '$who · accepted',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PbText.input.copyWith(fontSize: 16),
                ),
              ),
              Text(
                r.etaLabel,
                style: PbText.chip.copyWith(color: PbColors.ink),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            [r.chargerName, if (r.vehicle.isNotEmpty) r.vehicle].join(' · '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: PbText.bodySmall,
          ),
          if (r.note.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '"${r.note}"',
              style: PbText.bodySmall.copyWith(color: PbColors.ink),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: pending
                ? [
                    Expanded(
                      child: _Btn(
                        label: 'Decline',
                        onTap: () => onAnswer(r, HostAnswer.decline),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Btn(
                        label: 'Accept',
                        filled: true,
                        onTap: () => onAnswer(r, HostAnswer.accept),
                      ),
                    ),
                  ]
                : [
                    if (r.driverPhone.isNotEmpty) ...[
                      Expanded(
                        child: _Btn(
                          label: 'Call',
                          icon: LucideIcons.phone,
                          onTap: () => launchUrl(
                            Uri.parse('tel:${r.driverPhone}'),
                            mode: LaunchMode.externalApplication,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: _Btn(
                        label: 'Charging done',
                        filled: true,
                        onTap: () => onAnswer(r, HostAnswer.done),
                      ),
                    ),
                  ],
          ),
        ],
      ),
    );
  }
}

class _Btn extends StatelessWidget {
  const _Btn({
    required this.label,
    required this.onTap,
    this.filled = false,
    this.icon,
  });

  final String label;
  final VoidCallback onTap;
  final bool filled;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final Color fg = filled ? PbColors.white : PbColors.ink;
    return Material(
      color: filled ? PbColors.ink : PbColors.white,
      shape: const StadiumBorder(
        side: BorderSide(color: PbColors.ink, width: 1.5),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: fg),
                const SizedBox(width: 6),
              ],
              Text(label, style: PbText.chip.copyWith(fontSize: 14, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pops up when a new request arrives, wherever the host is in the app.
Future<HostAnswer?> showNewRequestDialog(
  BuildContext context,
  ChargeRequest r,
) {
  return showDialog<HostAnswer>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: PbColors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PbRadii.card),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('New charging request', style: PbText.cardTitle),
            const SizedBox(height: 12),
            HostRequestTile(
              request: r,
              onAnswer: (_, a) => Navigator.of(ctx).pop(a),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Decide later',
                style: PbText.chip.copyWith(color: PbColors.muted),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// "Charging done": asks what the driver paid (optional). Null = cancelled;
/// 0 = not given.
Future<int?> askAmountPaid(BuildContext context) {
  final TextEditingController c = TextEditingController();
  return showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: PbColors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PbRadii.card),
      ),
      title: const Text('Charging done', style: PbText.cardTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'How much did the driver pay you? It adds to your '
            'earnings. Leave empty to skip.',
            style: PbText.bodySmall,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: c,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(6),
            ],
            style: PbText.input,
            decoration: const InputDecoration(prefixText: '₹ '),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(
            'Cancel',
            style: PbText.chip.copyWith(color: PbColors.muted),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(int.tryParse(c.text) ?? 0),
          child: Text('Save', style: PbText.chip.copyWith(color: PbColors.ink)),
        ),
      ],
    ),
  );
  // The controller is left to the garbage collector: disposing it here
  // would break the TextField during the dialog's closing animation.
}
