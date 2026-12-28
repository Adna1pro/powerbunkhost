import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:powerbunkhost/core/tokens.dart';

/// White field with a 1.5px border that turns blue with a soft 4px ring on focus.
class PbTextField extends StatefulWidget {
  const PbTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.hint,
    this.leading,
    this.prefix,
    this.keyboardType,
    this.inputFormatters,
    this.maxLength,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autofocus = false,
    this.height = PbSpace.inputHeight,
    this.margin = EdgeInsets.zero,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? hint;

  /// Icon or widget at the far left (e.g. search icon).
  final Widget? leading;

  /// Widget before the text, e.g. the "+91" country selector.
  final Widget? prefix;

  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final bool autofocus;
  final double height;
  final EdgeInsetsGeometry margin;

  @override
  State<PbTextField> createState() => _PbTextFieldState();
}

class _PbTextFieldState extends State<PbTextField> {
  late FocusNode _focus;
  bool _ownsFocus = false;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode == null) {
      _focus = FocusNode();
      _ownsFocus = true;
    } else {
      _focus = widget.focusNode!;
    }
    _focus.addListener(_onFocus);
  }

  void _onFocus() {
    if (_focused != _focus.hasFocus && mounted) {
      setState(() => _focused = _focus.hasFocus);
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    if (_ownsFocus) _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: widget.margin,
      child: AnimatedContainer(
        duration: PbMotion.quick,
        height: widget.height,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: PbColors.white,
          borderRadius: BorderRadius.circular(PbRadii.field),
          border: Border.all(
            color: _focused ? PbColors.blue : PbColors.line,
            width: 1.5,
          ),
          boxShadow: _focused
              ? [
            BoxShadow(color: PbColors.focusRing, spreadRadius: 4),
          ]
              : const [],
        ),
        child: Row(
          children: [
            if (widget.leading != null) ...[
              widget.leading!,
              const SizedBox(width: 10),
            ],
            if (widget.prefix != null) ...[
              widget.prefix!,
              const SizedBox(width: 10),
            ],
            Expanded(
              child: TextField(
                controller: widget.controller,
                focusNode: _focus,
                autofocus: widget.autofocus,
                keyboardType: widget.keyboardType,
                inputFormatters: widget.inputFormatters,
                maxLength: widget.maxLength,
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmitted,
                textInputAction: widget.textInputAction,
                textCapitalization: widget.textCapitalization,
                cursorColor: PbColors.blue,
                style: PbText.input.copyWith(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.38,
                ),
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  counterText: '',
                  hintText: widget.hint,
                  hintStyle: PbText.input.copyWith(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.38,
                    color: PbColors.ink.withAlpha(0x4D),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}