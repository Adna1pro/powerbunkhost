import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_dialog.dart';

/// Confirmation dialog in the app's style. Returns true only if the user
/// taps the confirm button.
Future<bool> showPbConfirm(
    BuildContext context, {
      required String title,
      required String message,
      required String confirmLabel,
      bool destructive = true,
    }) async {
  final bool? result = await showPbDialog<bool>(
    context,
    builder: (ctx) => AlertDialog(
      backgroundColor: PbColors.sheet,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PbRadii.card),
        side: BorderSide(color: PbColors.line),
      ),
      titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      contentPadding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
      actionsPadding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      title: Text(title, style: PbText.cardTitle),
      content: Text(message, style: PbText.body),
      actions: [
        Row(
          children: [
            Expanded(
              child: PbDialogButton(
                label: 'Cancel',
                onTap: () => Navigator.of(ctx).pop(false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PbDialogButton(
                label: confirmLabel,
                filled: true,
                danger: destructive,
                onTap: () => Navigator.of(ctx).pop(true),
              ),
            ),
          ],
        ),
      ],
    ),
  );
  return result ?? false;
}
