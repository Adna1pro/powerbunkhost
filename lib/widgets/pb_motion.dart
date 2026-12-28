import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';

/// Small reusable movements. All of them stay still when the phone's
/// "Remove animations" setting is on.
bool pbReduceMotion(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// A list row that rises in once, a little after the row above it.
/// Only the first [maxRows] rows move, so long lists stay quick.
class PbRise extends StatefulWidget {
  const PbRise({super.key, required this.index, required this.child});

  final int index;
  final Widget child;

  static const int maxRows = 8;
  static const Duration duration = Duration(milliseconds: 420);
  static const Duration gap = Duration(milliseconds: 38);

  @override
  State<PbRise> createState() => _PbRiseState();
}

class _PbRiseState extends State<PbRise>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  AnimationController? _c;
  late Animation<double> _t;

  /// Kept while scrolled away, so a row doesn't rise again on the way back.
  @override
  bool get wantKeepAlive => _c != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c != null || widget.index >= PbRise.maxRows) return;
    if (pbReduceMotion(context)) return;
    final Duration wait = PbRise.gap * widget.index;
    final Duration total = PbRise.duration + wait;
    _c = AnimationController(vsync: this, duration: total);
    _t = CurvedAnimation(
      parent: _c!,
      curve: Interval(
        wait.inMilliseconds / total.inMilliseconds,
        1,
        curve: PbMotion.curve,
      ),
    );
    _c!.forward();
    updateKeepAlive();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_c == null) return widget.child;
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _t.value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, 16 * (1 - _t.value)),
          child: child,
        ),
      ),
    );
  }
}

/// A ring that grows out of a point and fades, again and again. Used under
/// the picked map pin.
class PbPulse extends StatefulWidget {
  const PbPulse({super.key, required this.size});

  final double size;

  @override
  State<PbPulse> createState() => _PbPulseState();
}

class _PbPulseState extends State<PbPulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (pbReduceMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _PulsePainter(_c),
      ),
    ),
  );
}

class _PulsePainter extends CustomPainter {
  _PulsePainter(this.t) : super(repaint: t);

  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final double v = Curves.easeOut.transform(t.value);
    // Flat ellipse: the ring lies on the ground, at the pin's tip.
    final Rect r = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: size.width * v,
      height: size.height * v * 0.5,
    );
    canvas.drawOval(
      r,
      Paint()..color = PbColors.mint.withValues(alpha: 0.45 * (1 - v)),
    );
    canvas.drawOval(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = PbColors.espresso.withValues(alpha: 0.55 * (1 - v)),
    );
  }

  @override
  bool shouldRepaint(_PulsePainter old) => old.t != t;
}

/// Grey rows shaped like the real cards, with a mint light passing over
/// them, while a list loads.
class PbSkeletonRows extends StatefulWidget {
  const PbSkeletonRows({super.key, this.count = 3});

  final int count;

  @override
  State<PbSkeletonRows> createState() => _PbSkeletonRowsState();
}

class _PbSkeletonRowsState extends State<PbSkeletonRows>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (pbReduceMotion(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h, [double r = 6]) => AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(r),
          gradient: LinearGradient(
            begin: Alignment(-3 + 4 * _c.value, 0),
            end: Alignment(-1 + 4 * _c.value, 0),
            colors: [PbColors.backdrop, PbColors.mintTint, PbColors.backdrop],
          ),
        ),
      ),
    );
    return Column(
      children: [
        for (int i = 0; i < widget.count; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: PbColors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: PbColors.line),
            ),
            child: Row(
              children: [
                bar(44, 44, 14),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      bar(i.isEven ? 170 : 140, 14),
                      const SizedBox(height: 8),
                      bar(i.isEven ? 110 : 130, 11),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Text that counts to its new number when it changes: "₹0" → "₹120".
/// Anything that isn't a plain whole number is shown as it is.
class PbCountText extends StatelessWidget {
  const PbCountText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  static final RegExp _number = RegExp(r'^(₹?)(\d{1,6})$');

  @override
  Widget build(BuildContext context) {
    final RegExpMatch? m = _number.firstMatch(text);
    if (m == null || pbReduceMotion(context)) return Text(text, style: style);
    final double to = double.parse(m[2]!);
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        // Starts at the real number, so nothing counts up on first show.
        tween: Tween<double>(begin: to, end: to),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => Text('${m[1]}${v.round()}', style: style),
      ),
    );
  }
}
