// lib/features/phase2/widgets/bottom_sheet_helper.dart
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart' show PbColors;
import '../../../core/theme/tokens.dart';

Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  required Widget child,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: PbColors.sheet,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(Tk.rSheet)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(
          Tk.padH, 12, Tk.padH, MediaQuery.of(ctx).viewInsets.bottom + 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(color: Tk.border, borderRadius: BorderRadius.circular(2)),
          ),
        ),
        const SizedBox(height: 18),
        Text(title, style: Ts.section),
        const SizedBox(height: 16),
        Flexible(child: SingleChildScrollView(child: child)),
      ]),
    ),
  );
}
