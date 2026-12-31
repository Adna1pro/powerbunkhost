import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';

class PbButton extends StatefulWidget {
  const PbButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.loadingLabel,
    this.color,
    this.icon,
    this.gradient = false,
  });

  final String label;

  /// null = disabled (28% opacity)
  final VoidCallback? onPressed;

  /// Shows a spinner and blocks taps.
  final bool loading;

  /// Words next to the spinner, e.g. "Saving…" (H8). Null = spinner only.
  final String? loadingLabel;

  /// Ink by default; pass PbColors.blue for the "Verified" state.
  final Color? color;

  final bool gradient;


  final IconData? icon;

  @override
  State<PbButton> createState() => _PbButtonState();
}

class _PbButtonState extends State<PbButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.loading;

  void _setPressed(bool v) {
    if (_pressed != v && mounted) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final bool dim = widget.onPressed == null && !widget.loading;

    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _enabled ? (_) => _setPressed(true) : null,
        onTapUp: _enabled ? (_) => _setPressed(false) : null,
        onTapCancel: _enabled ? () => _setPressed(false) : null,
        onTap: _enabled ? widget.onPressed : null,
        child: AnimatedScale(
          scale: _pressed ? 0.98 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: AnimatedOpacity(
            opacity: dim ? 0.28 : 1,
            duration: PbMotion.quick,
            child: AnimatedContainer(
              duration: PbMotion.quick,
              height: PbSpace.buttonHeight,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                color: widget.gradient ? null : (widget.color ?? PbColors.brand),
                gradient: widget.gradient ? PbColors.brandGradient : null,
                borderRadius: BorderRadius.circular(PbRadii.button),
              ),
              alignment: Alignment.center,
              child: AnimatedSwitcher(
                duration: PbMotion.quick,
                child: widget.loading
                    ? Row(
                  key: const ValueKey('loading'),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.6,
                        valueColor:
                        AlwaysStoppedAnimation<Color>(PbColors.onBrand),
                      ),
                    ),
                    if (widget.loadingLabel != null) ...[
                      const SizedBox(width: 10),
                      Text(widget.loadingLabel!, style: PbText.button),
                    ],
                  ],
                )
                    : Row(
                  key: ValueKey(widget.label),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.icon != null) ...[
                      Icon(widget.icon, size: 20, color: PbColors.onBrand),
                      const SizedBox(width: 8),
                    ],
                    // Shrinks instead of spilling out with large text.
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(widget.label, style: PbText.button),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}