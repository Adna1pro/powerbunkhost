import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/services/support_launcher.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_sheet.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// The reasons a host can pick: (code stored in Firestore, text shown).
/// The Firestore rules accept only these codes.
const List<(String, String)> kReportReasons = [
  ('not_working', 'Not working'),
  ('wrong_location', 'Wrong location'),
  ('wrong_details', 'Wrong details'),
  ('closed', 'Closed or removed'),
  ('other', 'Something else'),
];

/// What the host chose in the Report sheet.
class ReportChoice {
  const ReportChoice(this.reason, this.note);

  final String reason;
  final String note;
}

/// Report sheet: pick a reason, add an optional note. Returns null when
/// closed without sending.
Future<ReportChoice?> showReportSheet(
  BuildContext context, {
  required String stationName,
}) {
  return showPbSheet<ReportChoice>(
    context,
    builder: (ctx) => _ReportSheet(stationName: stationName),
  );
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({required this.stationName});

  final String stationName;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  String? _reason;
  final TextEditingController _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 28, 24, 28 + mq.padding.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 52,
              height: 52,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                gradient: PbColors.brandGradient,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                LucideIcons.flag300,
                size: 24,
                color: PbColors.onBrand,
              ),
            ),
            Text(
              'Report a problem',
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 24,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.7,
                color: PbColors.indigo,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              widget.stationName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: PbText.body,
            ),
            const SizedBox(height: 18),
            for (final (String, String) r in kReportReasons) ...[
              _ReasonRow(
                text: r.$2,
                selected: _reason == r.$1,
                onTap: () => setState(() => _reason = r.$1),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 8),
            TextField(
              controller: _note,
              maxLength: 500,
              maxLines: 3,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
              style: PbText.input,
              decoration: InputDecoration(
                hintText: 'Add a note (optional)',
                hintStyle: PbText.input.copyWith(
                  color: PbColors.muted,
                  fontWeight: FontWeight.w500,
                ),
                filled: true,
                fillColor: PbColors.white,
                counterStyle: PbText.bodySmall,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 16,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(PbRadii.field),
                  borderSide: BorderSide(color: PbColors.line),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(PbRadii.field),
                  borderSide: BorderSide(color: PbColors.blue, width: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 12),
            PbButton(
              label: 'Send report',
              gradient: true,
              onPressed: _reason == null
                  ? null
                  : () => Navigator.of(
                      context,
                    ).pop(ReportChoice(_reason!, _note.text.trim())),
            ),
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  SupportLauncher.open?.call();
                },
                child: Text(
                  'Problem with the app? Contact support',
                  style: PbText.link,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReasonRow extends StatelessWidget {
  const _ReasonRow({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: text,
      child: PbPressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: PbMotion.quick,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: PbColors.white,
            borderRadius: BorderRadius.circular(PbRadii.row),
            border: Border.all(
              color: selected ? PbColors.blue : PbColors.line,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(child: Text(text, style: PbText.cardTitle)),
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? PbColors.blue : PbColors.line,
                    width: 2,
                  ),
                ),
                child: selected
                    ? Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: PbColors.blue,
                          shape: BoxShape.circle,
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
