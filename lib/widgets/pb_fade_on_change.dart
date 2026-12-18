import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';

/// Plays a short fade-and-rise each time [value] changes, without
/// rebuilding [child] from scratch (its state, like the map, is kept).
/// Used for switching between the Host and Map tabs. A change to `false`
/// (the tab being hidden) plays nothing.
class PbFadeOnChange extends StatefulWidget {
  const PbFadeOnChange({super.key, required this.value, required this.child});

  final Object value;
  final Widget child;

  @override
  State<PbFadeOnChange> createState() => _PbFadeOnChangeState();
}

class _PbFadeOnChangeState extends State<PbFadeOnChange>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: PbMotion.card,
    value: 1,
  );
  late final Animation<double> _t =
      CurvedAnimation(parent: _c, curve: PbMotion.curve);

  @override
  void didUpdateWidget(PbFadeOnChange old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value &&
        widget.value != false &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: 0.4 + 0.6 * _t.value,
        child: Transform.translate(
          offset: Offset(0, 10 * (1 - _t.value)),
          child: child,
        ),
      ),
    );
  }
}
