import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';

class ReviewSection extends StatelessWidget {
  final String title;
  final VoidCallback? onEdit;
  final Widget child;
  final IconData icon;
  const ReviewSection({super.key, required this.title, this.onEdit, required this.child, this.icon = Icons.info_outline});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity, padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: PbColors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: PbColors.line)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Icon(icon, color: PbColors.ink, size: 21), const SizedBox(width: 10), Expanded(child: Text(title, style: TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 15, fontWeight: FontWeight.w600, color: PbColors.ink))), if (onEdit != null) TextButton(onPressed: onEdit, child: Text('Edit', style: TextStyle(fontFamily: 'PlusJakartaSans', color: PbColors.ink, fontWeight: FontWeight.w500)))]),
      const SizedBox(height: 6), child,
    ]),
  );
}
