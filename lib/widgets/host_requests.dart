import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/charge/charge_widgets.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:powerbunkhost/widgets/pb_dialog.dart';

/// What the host did with a request.
enum HostAnswer { accept, decline, done, report, block }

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
          color: pending ? PbColors.brand : PbColors.line,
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
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PbText.input.copyWith(fontSize: 16),
                ),
              ),
              if (r.driverUid.isNotEmpty)
                PopupMenuButton<HostAnswer>(
                  tooltip: 'Report or block',
                  color: PbColors.sheet,
                  icon: Icon(
                    LucideIcons.ellipsisVertical300,
                    size: 20,
                    color: PbColors.muted,
                  ),
                  onSelected: (a) => onAnswer(r, a),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: HostAnswer.report,
                      child: Text('Report driver', style: PbText.chip),
                    ),
                    PopupMenuItem(
                      value: HostAnswer.block,
                      child: Text(
                        'Block driver',
                        style: PbText.chip.copyWith(color: PbColors.error),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          // Under the name, so a long name has the whole line.
          ChargeLiveBadge(text: r.etaLabel, free: true),
          const SizedBox(height: 4),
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
                      child: PbDialogButton(
                        height: 46,
                        label: 'Decline',
                        onTap: () => onAnswer(r, HostAnswer.decline),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PbDialogButton(
                        height: 46,
                        label: 'Accept',
                        filled: true,
                        onTap: () => onAnswer(r, HostAnswer.accept),
                      ),
                    ),
                  ]
                : [
                    if (r.driverPhone.isNotEmpty) ...[
                      Expanded(
                        child: PbDialogButton(
                          height: 46,
                          label: 'Call',
                          icon: LucideIcons.phone300,
                          onTap: () => launchUrl(
                            Uri.parse('tel:${r.driverPhone}'),
                            mode: LaunchMode.externalApplication,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: PbDialogButton(
                        height: 46,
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

/// Pops up when a new request arrives, wherever the host is in the app.
Future<HostAnswer?> showNewRequestDialog(
  BuildContext context,
  ChargeRequest r,
) {
  HapticFeedback.mediumImpact();
  return showPbDialog<HostAnswer>(
    context,
    builder: (ctx) => Dialog(
      backgroundColor: PbColors.sheet,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PbRadii.card),
        side: BorderSide(color: PbColors.line),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('New charging request', style: PbText.cardTitle),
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
  return showPbDialog<int>(
    context,
    builder: (ctx) => AlertDialog(
      backgroundColor: PbColors.sheet,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PbRadii.card),
        side: BorderSide(color: PbColors.line),
      ),
      title: Text('Charging done', style: PbText.cardTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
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
      actionsPadding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      actions: [
        Row(
          children: [
            Expanded(
              child: PbDialogButton(
                label: 'Cancel',
                onTap: () => Navigator.of(ctx).pop(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PbDialogButton(
                label: 'Save',
                filled: true,
                onTap: () => Navigator.of(ctx).pop(int.tryParse(c.text) ?? 0),
              ),
            ),
          ],
        ),
      ],
    ),
  );
  // The controller is left to the garbage collector: disposing it here
  // would break the TextField during the dialog's closing animation.
}
