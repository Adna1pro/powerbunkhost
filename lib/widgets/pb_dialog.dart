import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_motion.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// showDialog with the app's opening movement: the box springs up from a
/// little smaller while the page behind dims.
Future<T?> showPbDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final bool still = pbReduceMotion(context);
  final CapturedThemes themes = InheritedTheme.capture(
    from: context,
    to: Navigator.of(context, rootNavigator: true).context,
  );
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: const Color(0x8C160E08),
    transitionDuration: still
        ? Duration.zero
        : const Duration(milliseconds: 280),
    pageBuilder: (context, _, __) =>
        themes.wrap(SafeArea(child: Builder(builder: builder))),
    transitionBuilder: (context, a, _, child) => FadeTransition(
      opacity: CurvedAnimation(
        parent: a,
        curve: const Interval(0, 0.6, curve: Curves.easeOut),
      ),
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.88, end: 1).animate(
          CurvedAnimation(
            parent: a,
            curve: Curves.easeOutBack,
            reverseCurve: Curves.easeIn,
          ),
        ),
        child: child,
      ),
    ),
  );
}

/// A full-size button for pop-ups and pairs of buttons.
class PbDialogButton extends StatelessWidget {
  const PbDialogButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.filled = false,
    this.danger = false,
    this.height = 50,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  /// The main choice.
  final bool filled;

  /// Filled in red: deletes something.
  final bool danger;
  final double height;

  @override
  Widget build(BuildContext context) {
    final Color bg = danger
        ? PbColors.error
        : (filled ? PbColors.brand : PbColors.white);
    final Color fg = danger
        ? (PbPalette.isDark ? Colors.black : Colors.white)
        : (filled ? PbColors.onBrand : PbColors.ink);
    return Semantics(
      button: true,
      child: PbPressable(
        onTap: onTap,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(PbRadii.button),
            border: Border.all(
              color: danger || filled ? bg : PbColors.cardEdge,
              width: 1.5,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 17, color: fg),
                  const SizedBox(width: 7),
                ],
                Text(
                  label,
                  style: PbText.chip.copyWith(fontSize: 14.5, color: fg),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
