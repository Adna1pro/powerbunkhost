import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_confirm_dialog.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// Edit sheet: rename, change details (type / property / location) or delete.
/// The name saves by itself (0.6s after you stop typing, and again when the
/// sheet closes). Empty = back to the automatic name.
/// Pops with 'edit' (open the change-details flow) or 'deleted'.
class ChargerEditSheet extends StatefulWidget {
  const ChargerEditSheet({
    super.key,
    required this.charger,
    required this.initial,
    required this.hint,
    required this.onSave,
    required this.onDelete,
  });

  final Charger charger;
  final String initial;
  final String hint;
  final Future<void> Function(String text) onSave;
  final Future<void> Function() onDelete;

  @override
  State<ChargerEditSheet> createState() => _ChargerEditSheetState();
}

class _ChargerEditSheetState extends State<ChargerEditSheet> {
  late final TextEditingController _ctl =
      TextEditingController(text: widget.initial);
  late String _saved = widget.initial.trim();
  Timer? _debounce;
  bool _deleting = false;
  String? _error;

  void _changed(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), _flush);
  }

  void _flush() {
    _debounce?.cancel();
    final String t = _ctl.text.trim();
    if (t == _saved) return;
    _saved = t;
    widget.onSave(t).catchError((Object e) {
      debugPrint('Saving charger name failed: $e');
    });
  }

  @override
  void dispose() {
    // Swipe-down or tap outside still saves the name, except when the
    // charger is being deleted (there is nothing left to rename).
    if (_deleting) {
      _debounce?.cancel();
    } else {
      _flush();
    }
    _ctl.dispose();
    super.dispose();
  }

  void _done() {
    _flush();
    Navigator.of(context).pop();
  }

  void _change() {
    _flush();
    Navigator.of(context).pop('edit');
  }
  void _manage() {
    _flush();
    Navigator.of(context).pop('manage');
  }


  Future<void> _delete() async {
    if (_deleting) return;
    FocusScope.of(context).unfocus();
    final bool ok = await showPbConfirm(
      context,
      title: 'Delete this charger?',
      message: "It will be removed from your account. This can't be undone.",
      confirmLabel: 'Delete',
    );
    if (!ok || !mounted) return;
    _debounce?.cancel();
    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await widget.onDelete();
      if (mounted) Navigator.of(context).pop('deleted');
    } catch (e) {
      debugPrint('Deleting charger failed: $e');
      if (!mounted) return;
      setState(() {
        _deleting = false;
        _error = "Couldn't delete this charger. Check your connection and "
            'try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final Charger c = widget.charger;
    final String address = [c.addressTitle, c.addressSubtitle]
        .where((e) => e.trim().isNotEmpty)
        .join(', ');

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: PbColors.line,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text('Edit charger', style: PbText.cardTitle),
              const SizedBox(height: 18),
              TextField(
                controller: _ctl,
                onChanged: _changed,
                onSubmitted: (_) => _done(),
                textInputAction: TextInputAction.done,
                textCapitalization: TextCapitalization.words,
                maxLength: 40,
                style: PbText.input,
                decoration: InputDecoration(
                  counterText: '',
                  hintText: widget.hint,
                  hintMaxLines: 1,
                  hintStyle: PbText.input.copyWith(
                    color: PbColors.muted,
                    fontWeight: FontWeight.w500,
                  ),
                  filled: true,
                  fillColor: PbColors.white,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(PbRadii.field),
                    borderSide: BorderSide(color: PbColors.line),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(PbRadii.field),
                    borderSide:
                        BorderSide(color: PbColors.blue, width: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Leave it empty to use the automatic name. Changes save '
                'by themselves.',
                style: PbText.bodySmall,
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                decoration: BoxDecoration(
                  color: PbColors.white,
                  borderRadius: BorderRadius.circular(PbRadii.field),
                  border: Border.all(color: PbColors.line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Charger details',
                            style: TextStyle(
                              fontFamily: PbText.family,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: PbColors.indigo,
                            ),
                          ),
                        ),
                        // A closed charger can only be reopened by the team.
                        if (c.canChange)
                          PbPressable(
                            onTap: _deleting ? null : _change,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text('Change', style: PbText.link),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _InfoRow(label: 'Type', value: c.kind.label),
                    _InfoRow(label: 'Status', value: c.statusLabel),
                    _InfoRow(
                      label: 'Place',
                      value: c.property == 'commercial'
                          ? 'Business'
                          : 'Home',
                    ),
                    _InfoRow(
                      label: 'Location',
                      value: address.isEmpty ? 'Not set' : address,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (c.stage == ChargerStage.live ||
                  c.stage == ChargerStage.verified) ...[
                PbButton(
                  label: 'Manage live settings',
                  icon: LucideIcons.settings300,
                  gradient: true,
                  onPressed: _deleting ? null : _manage,
                ),
                const SizedBox(height: 10),
              ],
              PbButton(label: 'Done', onPressed: _deleting ? null : _done),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: PbText.message),
              ],
              const SizedBox(height: 6),
              Center(
                child: TextButton.icon(
                  onPressed: _deleting ? null : _delete,
                  icon: _deleting
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: PbColors.error,
                          ),
                        )
                      : Icon(LucideIcons.trash2300,
                          size: 17, color: PbColors.error),
                  label: Text(
                    'Delete charger',
                    style: TextStyle(
                      fontFamily: PbText.family,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: PbColors.error,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 82,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: PbColors.muted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: PbText.family,
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: PbColors.indigo,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
