import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:powerbunkhost/core/tokens.dart';

/// Six-box OTP input: auto-advance, backspace-to-previous, paste, shake, error.
/// Control it from a screen with a GlobalKey<OtpFieldState>.
class OtpField extends StatefulWidget {
  const OtpField({
    super.key,
    this.length = 6,
    this.hasError = false,
    this.enabled = true,
    this.onChanged,
    this.onCompleted,
    this.onUserInteraction,
  });

  final int length;

  /// Red border and tinted fill on every box.
  final bool hasError;
  final bool enabled;

  /// Called with the current code on every change (may be shorter than length).
  final ValueChanged<String>? onChanged;

  /// Called once all boxes are filled.
  final ValueChanged<String>? onCompleted;

  /// Called when the user touches or types (used to cancel simulated autofill).
  final VoidCallback? onUserInteraction;

  @override
  State<OtpField> createState() => OtpFieldState();
}

class OtpFieldState extends State<OtpField>
    with SingleTickerProviderStateMixin {
  // Invisible character kept in every box so backspace on an "empty" box
  // still produces a text change we can detect.
  static const String _s = '\u200b';

  late final List<TextEditingController> _controllers;
  late final List<FocusNode> _focusNodes;
  late final AnimationController _shakeController;
  late final Animation<double> _shakeX;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(widget.length, (_) => TextEditingController());
    _focusNodes = List.generate(widget.length, (_) {
      final node = FocusNode();
      node.addListener(_refresh);
      return node;
    });
    for (int i = 0; i < widget.length; i++) {
      _setBox(i, '');
    }

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    // Keyframes from the HTML: 20% -7, 40% +7, 60% -7, 80% +7, 100% 0
    _shakeX = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0, end: -7), weight: 20),
      TweenSequenceItem(tween: Tween(begin: -7, end: 7), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 7, end: -7), weight: 20),
      TweenSequenceItem(tween: Tween(begin: -7, end: 7), weight: 20),
      TweenSequenceItem(tween: Tween(begin: 7, end: 0), weight: 20),
    ]).animate(_shakeController);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.removeListener(_refresh);
      f.dispose();
    }
    _shakeController.dispose();
    super.dispose();
  }

  // ---------- public API ----------

  String get code => List.generate(widget.length, _digit).join();

  /// Fill boxes from [digits] without moving focus (used by autofill demo).
  void setCode(String digits) {
    final d = digits.replaceAll(RegExp(r'\D'), '');
    for (int i = 0; i < widget.length; i++) {
      _setBox(i, i < d.length ? d[i] : '');
    }
    setState(() {});
    _emit();
  }

  void clear({bool refocus = true}) {
    for (int i = 0; i < widget.length; i++) {
      _setBox(i, '');
    }
    setState(() {});
    _emit();
    if (refocus) focusFirst();
  }

  void focusFirst() => _focusNodes.first.requestFocus();

  void unfocus() {
    for (final f in _focusNodes) {
      f.unfocus();
    }
  }

  Future<void> shake() => _shakeController.forward(from: 0);

  // ---------- internals ----------

  String _digit(int i) => _controllers[i].text.replaceAll(_s, '');

  void _setBox(int i, String d) {
    final text = '$_s$d';
    _controllers[i].value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _emit() {
    final c = code;
    widget.onChanged?.call(c);
    if (c.length == widget.length) widget.onCompleted?.call(c);
  }

  void _onBox(int i, String raw) {
    widget.onUserInteraction?.call();
    final prev = _digit(i); // value before this edit is already replaced, see below
    // NOTE: controller already holds the new text here, so derive from raw.
    String digits = raw.replaceAll(RegExp(r'\D'), '');

    // Backspace on an empty box: sentinel was deleted.
    if (raw.isEmpty) {
      _setBox(i, '');
      if (i > 0) {
        _setBox(i - 1, '');
        _focusNodes[i - 1].requestFocus();
      }
      setState(() {});
      _emit();
      return;
    }

    // User deleted this box's digit.
    if (digits.isEmpty) {
      _setBox(i, '');
      setState(() {});
      _emit();
      return;
    }

    if (digits.length == 1) {
      _setBox(i, digits);
      if (i < widget.length - 1) _focusNodes[i + 1].requestFocus();
    } else {
      // More than one digit: either typed over a filled box or a paste.
      final old = _lastDigits[i];
      if (old.isNotEmpty && digits.startsWith(old)) {
        digits = digits.substring(old.length);
      } else if (old.isNotEmpty && digits.endsWith(old) && digits.length == 2) {
        digits = digits.substring(0, 1);
      }
      if (digits.length == 1) {
        _setBox(i, digits);
        if (i < widget.length - 1) _focusNodes[i + 1].requestFocus();
      } else {
        // Paste: spread across all boxes from the first, like the HTML.
        final d = digits.length > widget.length
            ? digits.substring(0, widget.length)
            : digits;
        for (int j = 0; j < widget.length; j++) {
          _setBox(j, j < d.length ? d[j] : '');
        }
        final target = d.length >= widget.length ? widget.length - 1 : d.length;
        _focusNodes[target].requestFocus();
      }
    }
    setState(() {});
    _emit();
    prev; // keep analyzer quiet about unused local
  }

  // Digits as they were before the latest user edit.
  List<String> _lastDigits = const [];

  @override
  Widget build(BuildContext context) {
    _lastDigits = List.generate(widget.length, _digit);

    return Listener(
      onPointerDown: (_) => widget.onUserInteraction?.call(),
      child: AnimatedBuilder(
        animation: _shakeX,
        builder: (context, child) =>
            Transform.translate(offset: Offset(_shakeX.value, 0), child: child),
        child: Row(
          children: List.generate(widget.length, (i) {
            return Expanded(
              child: Padding(
                // Gaps of 9, shared out so every box is equally wide.
                padding: EdgeInsets.only(
                  left: 9 * i / widget.length,
                  right: 9 * (widget.length - 1 - i) / widget.length,
                ),
                child: _box(i),
              ),
            );
          }),
        ),
      ),
    );
  }

  Widget _box(int i) {
    final bool focused = _focusNodes[i].hasFocus;
    final bool filled = _digit(i).isNotEmpty;

    Color border = PbColors.line;
    if (widget.hasError) {
      border = PbColors.error;
    } else if (focused) {
      border = PbColors.blue;
    } else if (filled) {
      border = PbColors.indigo;
    }

    return Semantics(
      label: 'OTP digit ${i + 1}',
      textField: true,
      child: AnimatedContainer(
        duration: PbMotion.quick,
        height: PbSpace.otpHeight,
        decoration: BoxDecoration(
          color: widget.hasError ? PbColors.errorTint : PbColors.white,
          borderRadius: BorderRadius.circular(PbRadii.otpBox),
          border: Border.all(color: border, width: 1),
          boxShadow: focused && !widget.hasError
              ? [BoxShadow(color: PbColors.focusRing, spreadRadius: 4)]
              : const [],
        ),
        alignment: Alignment.center,
        child: TextField(
          controller: _controllers[i],
          focusNode: _focusNodes[i],
          enabled: widget.enabled,
          textAlign: TextAlign.center,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[0-9\u200b]')),
          ],
          style: PbText.otp,
          cursorColor: PbColors.blue,
          decoration: const InputDecoration(
            isCollapsed: true,
            border: InputBorder.none,
            counterText: '',
          ),
          onChanged: (v) => _onBox(i, v),
        ),
      ),
    );
  }
}