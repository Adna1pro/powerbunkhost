import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';

/// Opens the styled modal sheet. Used for the "Coming soon!" message.
Future<void> showPbBottomSheet(
    BuildContext context, {
      IconData icon = LucideIcons.zap300,
      required String title,
      required String message,
      String buttonLabel = 'Got it',
    }) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: false,
    backgroundColor: PbColors.cream,
    barrierColor: const Color(0x8C14101F), // ink at 55%
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(PbRadii.sheetTop),
      ),
    ),
    clipBehavior: Clip.antiAlias,
    sheetAnimationStyle: const AnimationStyle(
      duration: PbMotion.sheet,
      reverseDuration: Duration(milliseconds: 300),
      curve: PbMotion.curve,
      reverseCurve: Curves.easeIn,
    ),
    builder: (ctx) => PbBottomSheet(
      icon: icon,
      title: title,
      message: message,
      buttonLabel: buttonLabel,
      onPressed: () => Navigator.of(ctx).pop(),
    ),
  );
}

class PbBottomSheet extends StatelessWidget {
  const PbBottomSheet({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.buttonLabel,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final String message;
  final String buttonLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.of(context).padding.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(24, 30, 24, 32 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 56,
            height: 56,
            margin: const EdgeInsets.only(bottom: 18),
            decoration: BoxDecoration(
              gradient: PbColors.brandGradient,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(icon, size: 26, color: PbColors.onBrand),
          ),
          Text(
            title,
            style: TextStyle(
              fontFamily: PbText.family,
              fontSize: 26,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.78,
              color: PbColors.indigo,
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 24),
            child: Text(message, style: PbText.body.copyWith(height: 1.55)),
          ),
          PbButton(label: buttonLabel, onPressed: onPressed),
        ],
      ),
    );
  }
}
