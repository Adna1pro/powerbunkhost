import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/saved_charger.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_sheet.dart';

/// What the host chose in the Save sheet.
class SaveChoice {
  const SaveChoice.save(this.tag, this.label) : remove = false;
  const SaveChoice.remove()
      : tag = null,
        label = '',
        remove = true;

  final String? tag;
  final String label;
  final bool remove;
}

/// Save sheet: pick a tag (Home / Office / On my way) and an optional
/// custom label. Returns null when closed without a choice.
Future<SaveChoice?> showSaveTagSheet(
    BuildContext context, {
      required String stationName,
      required bool saved,
      String? tag,
      String label = '',
    }) {
  return showPbSheet<SaveChoice>(
    context,
    builder: (ctx) => _SaveTagSheet(
      stationName: stationName,
      saved: saved,
      tag: tag,
      label: label,
    ),
  );
}

class _SaveTagSheet extends StatefulWidget {
  const _SaveTagSheet({
    required this.stationName,
    required this.saved,
    required this.tag,
    required this.label,
  });

  final String stationName;
  final bool saved;
  final String? tag;
  final String label;

  @override
  State<_SaveTagSheet> createState() => _SaveTagSheetState();
}

class _SaveTagSheetState extends State<_SaveTagSheet> {
  late String? _tag = widget.tag;
  late final TextEditingController _label =
  TextEditingController(text: widget.label);

  @override
  void dispose() {
    _label.dispose();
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
              child: Icon(LucideIcons.bookmark,
                  size: 24, color: PbColors.onBrand),
            ),
            Text(
              widget.saved ? 'Saved charger' : 'Save this charger',
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.7,
                color: PbColors.indigo,
              ),
            ),
            const SizedBox(height: 4),
            Text(widget.stationName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: PbText.body),
            const SizedBox(height: 20),
            Text('Tag (optional)', style: PbText.cardTitle),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final String t in SavedCharger.tags)
                  _TagChip(
                    text: t,
                    selected: _tag == t,
                    // Tap again to clear the tag.
                    onTap: () => setState(() => _tag = _tag == t ? null : t),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Text('Your own label (optional)', style: PbText.cardTitle),
            const SizedBox(height: 10),
            TextField(
              controller: _label,
              maxLength: SavedCharger.maxLabel,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              style: PbText.input,
              decoration: _fieldDecoration('For example: near the mall'),
            ),
            const SizedBox(height: 12),
            PbButton(
              label: widget.saved ? 'Update' : 'Save',
              gradient: true,
              onPressed: () => Navigator.of(context)
                  .pop(SaveChoice.save(_tag, _label.text.trim())),
            ),
            if (widget.saved)
              Align(
                alignment: Alignment.center,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () =>
                      Navigator.of(context).pop(const SaveChoice.remove()),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text('Remove from saved',
                        style: TextStyle(
                          fontFamily: PbText.family,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: PbColors.error,
                        )),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

InputDecoration _fieldDecoration(String hint) {
  OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(PbRadii.field),
    borderSide: BorderSide(color: c, width: w),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: PbText.input.copyWith(
      color: PbColors.muted,
      fontWeight: FontWeight.w500,
    ),
    filled: true,
    fillColor: PbColors.white,
    counterStyle: PbText.bodySmall,
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
    enabledBorder: border(PbColors.line),
    focusedBorder: border(PbColors.blue, 2),
  );
}

class _TagChip extends StatelessWidget {
  const _TagChip({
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
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: PbMotion.quick,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          decoration: BoxDecoration(
            color: selected ? PbColors.blue : PbColors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: selected ? PbColors.blue : PbColors.line,
            ),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontFamily: PbText.family,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: selected ? PbColors.onBrand : PbColors.indigo,
            ),
          ),
        ),
      ),
    );
  }
}