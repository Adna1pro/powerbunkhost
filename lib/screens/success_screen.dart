import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/state/onboarding_state.dart';
import 'package:powerbunkhost/widgets/pb_header.dart';
import 'package:provider/provider.dart';

/// Shown right after a charger is saved.
/// A battery charges from 0 to 100% over ~5 seconds, then the app moves on
/// by itself. No buttons, no countdown text.
class SuccessScreen extends StatefulWidget {
  const SuccessScreen({super.key});

  @override
  State<SuccessScreen> createState() => _SuccessScreenState();
}

class _SuccessScreenState extends State<SuccessScreen>
    with TickerProviderStateMixin {
  // One 5s timeline, sliced with Interval:
  //   battery pops in   0.00s - 0.45s
  //   charging fill     0.35s - 4.40s
  //   done (check+ring) 4.40s - 5.00s
  static const int _totalMs = 5000;
  static const Curve _pop = Cubic(0.2, 1.4, 0.4, 1);

  // Main timeline (plays once).
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _totalMs),
  );

  // Gentle loop for the shimmer sweep, bolt pulse and glow.
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  Timer? _timer;
  bool _started = false;
  bool _buzzed = false;

  @override
  void initState() {
    super.initState();
    // One soft tap the moment the battery reaches 100%.
    _c.addListener(() {
      if (!_buzzed && _c.value * _totalMs >= 4400) {
        _buzzed = true;
        HapticFeedback.lightImpact();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (MediaQuery.of(context).disableAnimations) {
      _c.value = 1;
    } else {
      _c.forward();
      _loop.repeat();
    }
    // The screen always stays for 5 seconds, animated or not.
    _timer = Timer(const Duration(milliseconds: _totalMs), _finish);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    _loop.dispose();
    super.dispose();
  }

  void _finish() {
    if (!mounted) return;
    final s = context.read<OnboardingState>();
    s.setTab(HomeTab.host);
    s.goTo(OnboardingStep.dashboard);
  }

  double _slice(double beginMs, double endMs, Curve curve) =>
      Interval(beginMs / _totalMs, endMs / _totalMs, curve: curve)
          .transform(_c.value);

  @override
  @override
  Widget build(BuildContext context) {
    return PopScope(
      // The screen leaves on its own; the back button does nothing here.
      canPop: false,
      child: Scaffold(
        backgroundColor: PbColors.cream,
        body: Stack(
          children: [
            // Same two brand glows as the other onboarding screens.
            Positioned(
              top: -130,
              right: -110,
              child: _Glow(PbColors.yellow.withAlpha(26), 340),
            ),
            Positioned(
              top: -90,
              right: 50,
              child: _Glow(PbColors.blue.withAlpha(23), 290),
            ),
            SafeArea(
              child: Padding(
                padding:
                const EdgeInsets.symmetric(horizontal: PbSpace.screenH),
                child: Column(
                  children: [
                    const PbHeader(),
                    Expanded(
                      child: Center(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                height: 300,
                                width: double.infinity,
                                child: AnimatedBuilder(
                                  animation: Listenable.merge([_c, _loop]),
                                  builder: (context, _) => _buildStage(),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Your charger is under review',
                                textAlign: TextAlign.center,
                                style: PbText.h1.copyWith(fontSize: 29),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                "Our team will verify it. We'll let you know once it's approved.",
                                textAlign: TextAlign.center,
                                style: PbText.body,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStage() {
    const double batteryW = 240;
    const double batteryH = 128;

    final double enter = _slice(0, 450, _pop);
    final double fill = _slice(350, 4400, Curves.easeInOutCubic);
    final double badge = _slice(4400, 4900, _pop);
    final double ring = _slice(4400, 5000, Curves.easeOut);
    final double pulse = (math.sin(_loop.value * 2 * math.pi) + 1) / 2;
    final bool charging = fill > 0 && fill < 1;

    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Soft yellow glow behind the battery, breathing while it charges.
        Opacity(
          opacity: enter.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: charging ? 0.92 + 0.08 * pulse : 1,
            child: Container(
              width: 270,
              height: 270,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [Color(0x14000000), Color(0x00000000)],
                ),
              ),
            ),
          ),
        ),

        // One ring expands and fades when it hits 100%.
        if (ring > 0 && ring < 1)
          Opacity(
            opacity: 1 - ring,
            child: Transform.scale(
              scale: 0.7 + 0.9 * ring,
              child: Container(
                width: 190,
                height: 190,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: PbColors.yellow, width: 4),
                ),
              ),
            ),
          ),

        // Battery + the thin charging line under it.
        Transform.scale(
          scale: enter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: batteryW,
                height: batteryH,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _BatteryPainter(
                          fill: fill,
                          shimmer: _loop.value,
                        ),
                      ),
                    ),
                    // Bolt, centred in the battery body (nub is 14px wide).
                    Padding(
                      padding: const EdgeInsets.only(right: 14),
                      child: Center(
                        child: Transform.scale(
                          scale: charging ? 1 + 0.07 * pulse : 1,
                          child: const SizedBox(
                            width: 46,
                            height: 46,
                            child: CustomPaint(painter: _BoltPainter()),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: SizedBox(
                  width: batteryW,
                  height: 6,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: ColoredBox(color: PbColors.line),
                      ),
                      FractionallySizedBox(
                        widthFactor: fill.clamp(0.0, 1.0),
                        alignment: Alignment.centerLeft,
                        child: ColoredBox(
                          color: PbColors.yellow,
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Blue check pops in at the battery's top-right when it's full.
        Transform.translate(
          offset: const Offset(108, -92),
          child: Transform.scale(
            scale: badge,
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: PbColors.blue,
                shape: BoxShape.circle,
                border: Border.all(color: PbColors.cream, width: 4),
              ),
              child: Icon(
                LucideIcons.check300,
                size: 24,
                color: PbColors.onBrand,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Battery outline + yellow fill + a light shimmer sweeping across the fill.
class _BatteryPainter extends CustomPainter {
  const _BatteryPainter({required this.fill, required this.shimmer});

  final double fill; // 0..1
  final double shimmer; // 0..1, looping

  static const double _nubW = 14;
  static const double _stroke = 6;

  @override
  void paint(Canvas canvas, Size size) {
    final double bodyW = size.width - _nubW;
    final Rect body = Rect.fromLTWH(0, 0, bodyW, size.height);

    // White body with an ink outline (drawn last so it sits on top).
    final RRect outer = RRect.fromRectAndRadius(
      body.deflate(_stroke / 2),
      const Radius.circular(34),
    );
    canvas.drawRRect(outer, Paint()..color = PbColors.white);

    // Yellow fill, clipped to the inside of the outline.
    final Rect inner = body.deflate(_stroke + 6);
    final RRect innerR =
    RRect.fromRectAndRadius(inner, const Radius.circular(22));

    if (fill > 0) {
      canvas.save();
      canvas.clipRRect(innerR);

      final double w = inner.width * fill;
      final RRect fillR = RRect.fromLTRBR(
        inner.left,
        inner.top,
        inner.left + w,
        inner.bottom,
        const Radius.circular(22),
      );
      canvas.drawRRect(fillR, Paint()..color = PbColors.mintFill);

      // Shimmer: a slanted light band sliding left to right inside the fill.
      if (fill < 1) {
        canvas.save();
        canvas.clipRRect(fillR);
        final double x = inner.left - 50 + (w + 100) * shimmer;
        final Path band = Path()
          ..moveTo(x, inner.top)
          ..lineTo(x + 34, inner.top)
          ..lineTo(x + 6, inner.bottom)
          ..lineTo(x - 28, inner.bottom)
          ..close();
        canvas.drawPath(band, Paint()..color = Colors.white.withAlpha(96));
        canvas.restore();
      }
      canvas.restore();
    }

    // Ink outline.
    canvas.drawRRect(
      outer,
      Paint()
        ..color = PbColors.indigo
        ..style = PaintingStyle.stroke
        ..strokeWidth = _stroke,
    );

    // Terminal nub on the right; turns yellow when the battery is full.
    final double full = ((fill - 0.97) / 0.03).clamp(0.0, 1.0);
    final RRect nub = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        bodyW + 2,
        size.height / 2 - 22,
        _nubW - 4,
        44,
      ),
      const Radius.circular(6),
    );
    canvas.drawRRect(
      nub,
      Paint()..color = Color.lerp(PbColors.indigo, PbColors.mintFill, full)!,
    );
  }

  @override
  bool shouldRepaint(covariant _BatteryPainter old) =>
      old.fill != fill || old.shimmer != shimmer;
}

/// Filled lightning bolt in ink (24x24 icon grid scaled to the box).
class _BoltPainter extends CustomPainter {
  const _BoltPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double k = size.width / 24;
    final Path p = Path()
      ..moveTo(13 * k, 2 * k)
      ..lineTo(3 * k, 14 * k)
      ..lineTo(12 * k, 14 * k)
      ..lineTo(11 * k, 22 * k)
      ..lineTo(21 * k, 10 * k)
      ..lineTo(12 * k, 10 * k)
      ..close();

    canvas.drawPath(p, Paint()..color = PbColors.indigo);
    canvas.drawPath(
      p,
      Paint()
        ..color = PbColors.indigo
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * k
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _BoltPainter oldDelegate) => true; // colours follow the theme
}

/// Soft radial circle used as a background glow.
class _Glow extends StatelessWidget {
  const _Glow(this.color, this.size);

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withAlpha(0)]),
        ),
      ),
    );
  }
}