import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/tour/tour_steps.dart';
import 'package:powerbunkhost/features/tour/welcome_card.dart';
import 'package:powerbunkhost/widgets/pb_motion.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

enum TourEnd {
  done,
  skipped,

  /// "Share my charger" on the welcome card.
  share,
}

/// Shows [steps] one after another on top of the page that is open. The page
/// stays where it is: it only gets darker, with a hole around the button the
/// tip is about.
///
/// The tips are a see-through route, so Android's back button, screen
/// readers and "close everything" treat them like any other page.
Future<TourEnd?> showTour(
  BuildContext context, {
  required List<TourStep> steps,
  bool welcome = false,
  String lastLabel = 'Got it',
}) => Navigator.of(context).push<TourEnd>(
  PageRouteBuilder<TourEnd>(
    opaque: false,
    transitionDuration: PbMotion.quick,
    reverseTransitionDuration: PbMotion.quick,
    pageBuilder: (_, __, ___) =>
        TourView(steps: steps, welcome: welcome, lastLabel: lastLabel),
    transitionsBuilder: (_, a, __, child) =>
        FadeTransition(opacity: a, child: child),
  ),
);

/// Said once after Skip.
const String kTourSkipped =
    'You can see the tips again in Profile, under App tutorial.';

/// The app's dark message bar, above a button at the bottom of the page.
SnackBar pbSnack(String text) => SnackBar(
  behavior: SnackBarBehavior.floating,
  backgroundColor: PbColors.brand,
  margin: const EdgeInsets.fromLTRB(24, 0, 24, 108),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
  content: Text(
    text,
    style: TextStyle(
      fontFamily: PbText.family,
      fontSize: 14.5,
      fontWeight: FontWeight.w600,
      color: PbColors.onBrand,
    ),
  ),
);

class TourView extends StatefulWidget {
  const TourView({
    super.key,
    required this.steps,
    this.welcome = false,
    this.lastLabel = 'Got it',
  });

  final List<TourStep> steps;
  final bool welcome;
  final String lastLabel;

  @override
  State<TourView> createState() => _TourViewState();
}

class _TourViewState extends State<TourView>
    with SingleTickerProviderStateMixin {
  /// -1 = the welcome card.
  late int _i = widget.welcome ? -1 : 0;

  /// The page is moving to the next button; no tip shows meanwhile.
  bool _moving = false;
  bool _closed = false;
  Rect? _hole;

  /// Each tip arrives with it: the ring closes in, the card rises.
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: PbMotion.screen,
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _in,
    curve: PbMotion.curve,
  );

  TourStep? get _step => _i < 0 ? null : widget.steps[_i];
  bool get _last => _i == widget.steps.length - 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _follow();
      _i < 0 ? _arrive() : _open(_i);
    });
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  void _arrive() =>
      pbReduceMotion(context) ? _in.value = 1 : _in.forward(from: 0);

  /// After every frame that is drawn anyway: is the button still there?
  void _follow() {
    if (!mounted) return;
    if (!_moving && !_closed) {
      final Rect? r = _measure();
      if (r != _hole) setState(() => _hole = r);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow());
  }

  Rect? _measure() {
    final TourStep? s = _step;
    final Rect? r = s?.target();
    // Whole pixels, so a button at rest doesn't redraw the tips.
    if (r == null || r.isEmpty) return null;
    final Rect p = r.inflate(s!.pad);
    return Rect.fromLTRB(
      p.left.roundToDouble(),
      p.top.roundToDouble(),
      p.right.roundToDouble(),
      p.bottom.roundToDouble(),
    );
  }

  Future<void> _open(int i) async {
    final TourStep s = widget.steps[i];
    setState(() {
      _i = i;
      _moving = true;
      _in.value = 0;
    });
    try {
      await s.prepare?.call();
    } catch (e) {
      debugPrint('[tour] $e');
    }
    if (!mounted || _closed) return;
    setState(() {
      _moving = false;
      _hole = _measure();
    });
    _arrive();
  }

  void _go(int to) {
    if (_moving || _closed) return;
    _step?.leave?.call();
    to < widget.steps.length ? _open(to) : _close(TourEnd.done);
  }

  void _next() => _go(_i + 1);

  void _skip() {
    if (_closed) return;
    if (!_moving) _step?.leave?.call();
    _close(TourEnd.skipped);
  }

  void _close(TourEnd end) {
    if (_closed) return;
    _closed = true;
    Navigator.of(context).pop(end);
  }

  void _tapTarget() {
    final VoidCallback? own = _step?.onTarget;
    if (own == null) return _next();
    if (_moving || _closed) return;
    _close(TourEnd.done);
    own();
  }

  @override
  Widget build(BuildContext context) {
    final TourStep? s = _step;
    final Rect? hole = _moving ? null : _hole;
    return PopScope<TourEnd>(
      canPop: false,
      // Back = one tip back, and out from the first one.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _i > 0 ? _go(_i - 1) : _skip();
      },
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          fit: StackFit.expand,
          children: [
            TweenAnimationBuilder<double>(
              // Lighter while the map moves, so the move can be seen.
              tween: Tween<double>(end: _moving ? 0.2 : 0.66),
              duration: PbMotion.quick,
              builder: (_, dim, __) => CustomPaint(
                painter: _DimPainter(
                  hole: hole,
                  radius: s?.radius,
                  dim: dim,
                  t: _t,
                ),
              ),
            ),
            if (hole != null)
              Positioned.fromRect(
                rect: hole,
                child: ExcludeSemantics(
                  child: GestureDetector(
                    key: const ValueKey<String>('tour-target'),
                    behavior: HitTestBehavior.opaque,
                    onTap: _tapTarget,
                  ),
                ),
              ),
            if (s == null)
              _rise(
                SafeArea(
                  minimum: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: WelcomeCard(
                      onSkip: _skip,
                      onFind: _next,
                      onShare: () => _close(TourEnd.share),
                    ),
                  ),
                ),
              )
            else if (!_moving)
              _rise(
                CustomMultiChildLayout(
                  delegate: _TipLayout(
                    hole: hole,
                    safe: MediaQuery.viewPaddingOf(context),
                  ),
                  children: [
                    LayoutId(id: _Part.pointer, child: const _Pointer()),
                    LayoutId(
                      id: _Part.card,
                      child: _TipCard(
                        key: ValueKey<int>(_i),
                        step: s,
                        index: _i,
                        count: widget.steps.length,
                        action: _last ? widget.lastLabel : 'Next',
                        onSkip: _last ? null : _skip,
                        onPrevious: _i > 0 ? () => _go(_i - 1) : null,
                        onNext: _next,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _rise(Widget child) => AnimatedBuilder(
    animation: _t,
    child: child,
    builder: (_, c) => Opacity(
      opacity: _t.value.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, 16 * (1 - _t.value)),
        child: c,
      ),
    ),
  );
}

/// The dark layer with a hole, and the white ring around it.
class _DimPainter extends CustomPainter {
  _DimPainter({
    required this.hole,
    required this.radius,
    required this.dim,
    required this.t,
  }) : super(repaint: t);

  final Rect? hole;
  final double? radius;
  final double dim;
  final Animation<double> t;

  static const double _ring = 2.5;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint dark = Paint()..color = PbColors.scrim.withValues(alpha: dim);
    final Rect? h = hole;
    if (h == null) {
      canvas.drawRect(Offset.zero & size, dark);
      return;
    }
    final double v = t.value.clamp(0.0, 1.0);
    // Closes in on the button: a bit larger at first.
    final Rect r = Rect.fromCenter(
      center: h.center,
      width: h.width + 28 * (1 - v),
      height: h.height + 28 * (1 - v),
    );
    final RRect shape = RRect.fromRectAndRadius(
      r,
      Radius.circular(math.min(radius ?? double.infinity, r.shortestSide / 2)),
    );
    canvas
      ..drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addRRect(shape),
        dark,
      )
      ..drawRRect(
        shape,
        Paint()..color = PbColors.scrim.withValues(alpha: dim * (1 - v)),
      )
      ..drawRRect(
        shape.inflate(_ring / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _ring
          ..color = PbColors.ring.withValues(alpha: v),
      );
  }

  @override
  bool shouldRepaint(_DimPainter old) =>
      old.hole != hole || old.radius != radius || old.dim != dim;
}

enum _Part { pointer, card }

/// Puts the tip on the side of the button where it fits.
class _TipLayout extends MultiChildLayoutDelegate {
  _TipLayout({required this.hole, required this.safe});

  final Rect? hole;
  final EdgeInsets safe;

  static const double _side = 24;
  static const double _gap = 14;

  @override
  void performLayout(Size size) {
    final double top = safe.top + 12;
    final double bottom = size.height - safe.bottom - 16;
    final double w = math.min(size.width - 2 * _side, 420);
    final Size card = layoutChild(
      _Part.card,
      BoxConstraints(
        minWidth: w,
        maxWidth: w,
        maxHeight: math.max(0, bottom - top),
      ),
    );
    final Size arrow = layoutChild(_Part.pointer, const BoxConstraints());

    final Rect? h = hole;
    if (h == null) {
      positionChild(
        _Part.card,
        Offset((size.width - w) / 2, bottom - card.height),
      );
      positionChild(_Part.pointer, Offset(0, size.height * 2)); // out of sight
      return;
    }
    final bool fitsBelow = h.bottom + _gap + card.height <= bottom;
    final bool fitsAbove = h.top - _gap - card.height >= top;
    final bool below = h.center.dy < size.height * 0.48
        ? fitsBelow || !fitsAbove
        : fitsBelow && !fitsAbove;
    final double x = (h.center.dx - w / 2).clamp(
      _side,
      math.max(_side, size.width - _side - w),
    );
    final double y = (below ? h.bottom + _gap : h.top - _gap - card.height)
        .clamp(top, math.max(top, bottom - card.height));
    positionChild(_Part.card, Offset(x, y));

    // Half of the turned square shows, on the edge that faces the button.
    final bool covers = !fitsBelow && !fitsAbove;
    final double px = h.center.dx.clamp(x + 22, x + w - 22);
    positionChild(
      _Part.pointer,
      covers
          ? Offset(0, size.height * 2)
          : Offset(
              px - arrow.width / 2,
              (below ? y : y + card.height) - arrow.height / 2,
            ),
    );
  }

  @override
  bool shouldRelayout(_TipLayout old) => old.hole != hole || old.safe != safe;
}

class _Pointer extends StatelessWidget {
  const _Pointer();

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: math.pi / 4,
    child: Container(
      width: 16,
      height: 16,
      decoration: BoxDecoration(
        color: PbColors.tip,
        borderRadius: BorderRadius.circular(3),
      ),
    ),
  );
}

class _TipCard extends StatelessWidget {
  const _TipCard({
    super.key,
    required this.step,
    required this.index,
    required this.count,
    required this.action,
    required this.onSkip,
    required this.onPrevious,
    required this.onNext,
  });

  final TourStep step;
  final int index;
  final int count;
  final String action;
  final VoidCallback? onSkip;
  final VoidCallback? onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true, // read out when the tip changes
      explicitChildNodes: true,
      child: Container(
        decoration: BoxDecoration(
          color: PbColors.tip,
          borderRadius: BorderRadius.circular(24),
        ),
        padding: const EdgeInsets.fromLTRB(18, 17, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    step.title,
                    style: PbText.cardTitle.copyWith(
                      fontSize: 18.5,
                      color: PbColors.ink,
                    ),
                  ),
                ),
                if (count > 1) ...[
                  const SizedBox(width: 10),
                  Text(
                    '${index + 1} of $count',
                    style: PbText.bodySmall.copyWith(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 5),
            Flexible(
              child: SingleChildScrollView(
                child: Text(
                  step.body,
                  style: PbText.body.copyWith(fontSize: 15.5, height: 1.45),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (onSkip != null)
                  TourButton(
                    label: 'Skip',
                    onTap: onSkip!,
                    look: TourLook.text,
                  ),
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (onPrevious != null)
                        TourButton(
                          label: 'Previous',
                          onTap: onPrevious!,
                          look: TourLook.soft,
                        ),
                      TourButton(label: action, onTap: onNext),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

enum TourLook { filled, soft, text }

/// The small pill buttons on the tips and the welcome card.
class TourButton extends StatelessWidget {
  const TourButton({
    super.key,
    required this.label,
    required this.onTap,
    this.look = TourLook.filled,
    this.big = false,
  });

  final String label;
  final VoidCallback onTap;
  final TourLook look;

  /// On the welcome card: higher, and as wide as its slot.
  final bool big;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    onTap: onTap,
    child: PbPressable(
      onTap: onTap,
      child: Container(
        constraints: BoxConstraints(minHeight: big ? 54 : 44),
        padding: switch (look) {
          _ when big => const EdgeInsets.symmetric(horizontal: 8),
          TourLook.filled => const EdgeInsets.symmetric(horizontal: 22),
          TourLook.soft => const EdgeInsets.symmetric(horizontal: 15),
          TourLook.text => const EdgeInsets.only(right: 10),
        },
        decoration: BoxDecoration(
          color: switch (look) {
            TourLook.filled => PbColors.brand,
            TourLook.soft => PbColors.tipSoft,
            TourLook.text => null,
          },
          borderRadius: BorderRadius.circular(PbRadii.button),
        ),
        child: Center(
          widthFactor: big ? null : 1,
          heightFactor: 1,
          child: Text(
            label,
            style: PbText.button.copyWith(
              fontSize: big ? 16 : 15,
              color: switch (look) {
                TourLook.filled => PbColors.onBrand,
                TourLook.soft => PbColors.ink,
                TourLook.text => PbColors.muted,
              },
            ),
          ),
        ),
      ),
    ),
  );
}
