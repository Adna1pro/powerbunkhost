import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_motion.dart';

/// A small cartoon: a driver waves, the car rolls up to a home charger and
/// power runs through the cable. Each moving part is its own layer.
class HostScene extends StatefulWidget {
  const HostScene({super.key});

  @override
  State<HostScene> createState() => _HostSceneState();
}

class _HostSceneState extends State<HostScene> with TickerProviderStateMixin {
  static const Size _size = Size(342, 206);

  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  );
  late final AnimationController _flow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  late final Animation<double> _drive = CurvedAnimation(
    parent: _in,
    curve: const Interval(0, 0.36, curve: PbMotion.curve),
  );
  late final Animation<double> _wave = CurvedAnimation(
    parent: _in,
    curve: const Interval(0.2, 1),
  );
  late final Animation<double> _tag = CurvedAnimation(
    parent: _in,
    curve: const Interval(0.23, 0.4, curve: PbMotion.curve),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (pbReduceMotion(context)) {
      _in.value = 1;
      _flow.stop();
    } else if (!_flow.isAnimating) {
      _in.forward();
      _flow.repeat();
    }
  }

  @override
  void dispose() {
    _in.dispose();
    _flow.dispose();
    super.dispose();
  }

  Widget _layer(String art) => SvgPicture.string(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 128 342 206">$art</svg>',
    width: _size.width,
    height: _size.height,
  );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      image: true,
      label: "A driver charging an electric car at a host's home",
      excludeSemantics: true,
      child: ColoredBox(
        color: const Color(0xFF0A0A0A),
        child: FittedBox(
          fit: BoxFit.cover,
          clipBehavior: Clip.hardEdge,
          child: SizedBox.fromSize(
            size: _size,
            child: RepaintBoundary(
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  _layer(_ground + _house + _cable),
                  Positioned.fill(
                    child: CustomPaint(painter: _FlowPainter(_flow)),
                  ),
                  AnimatedBuilder(
                    animation: _drive,
                    child: _layer(_car),
                    builder: (_, c) => Transform.translate(
                      offset: Offset(-230 * (1 - _drive.value), 0),
                      child: c,
                    ),
                  ),
                  _layer(_man),
                  AnimatedBuilder(
                    animation: _wave,
                    child: _layer(_arm),
                    builder: (_, c) => Transform.rotate(
                      // Two waves, around the shoulder.
                      angle:
                          math.pi /
                          10 *
                          math.pow(math.sin(_wave.value * 2 * math.pi), 2),
                      origin: const Offset(43 - 171, 218 - 128 - 103),
                      child: c,
                    ),
                  ),
                  AnimatedBuilder(
                    animation: _tag,
                    child: _layer(_bolt),
                    builder: (_, c) => Opacity(
                      opacity: _tag.value.clamp(0.0, 1.0),
                      child: Transform.translate(
                        offset: Offset(0, 16 * (1 - _tag.value)),
                        child: c,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A short bright dash that runs along the cable, from the charger to the
/// car.
class _FlowPainter extends CustomPainter {
  _FlowPainter(this.t) : super(repaint: t);

  final Animation<double> t;

  static final Path _path = Path()
    ..moveTo(246, 136)
    ..relativeCubicTo(0, 34, -22, 40, -32, 24)
    ..relativeCubicTo(-10, -16, -6, -24, -15, -24);

  @override
  void paint(Canvas canvas, Size size) {
    if (!t.isAnimating) return;
    final metric = _path.computeMetrics().first;
    final double at = t.value * (metric.length + 10) - 10;
    canvas.drawPath(
      metric.extractPath(math.max(0, at), math.min(metric.length, at + 10)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFFFFF),
    );
  }

  @override
  bool shouldRepaint(_FlowPainter old) => false;
}

const String _ground = '''
<circle cx="236" cy="150" r="112" fill="#1D1D21"/>
<path d="M0 312h342v72H0z" fill="#1D1D21"/>
<g stroke="#3A3A40" stroke-width="3" stroke-linecap="round">
<path d="M22 340h40M96 356h60M210 342h44M284 360h34"/>
</g>
<g fill="#55555C">
<circle cx="46" cy="70" r="2.5"/>
<circle cx="104" cy="42" r="2"/>
<circle cx="82" cy="126" r="2"/>
<circle cx="306" cy="40" r="2.5"/>
<circle cx="160" cy="66" r="2"/>
</g>
''';

const String _house = '''
<path d="M222 190h104v122H222z" fill="#FFFFFF"/>
<path d="M208 194l66-58 66 58z" fill="#8E8E93"/>
<path d="M300 146v-20h14v32z" fill="#6A6A70"/>
<path d="M278 246a4 4 0 0 1 4-4h28a4 4 0 0 1 4 4v66h-36z" fill="#2A2A2F"/>
<circle cx="306" cy="280" r="2.5" fill="#fff"/>
<rect x="280" y="204" width="32" height="24" rx="4" fill="#D9D9D9"/>
<path d="M296 204v24M280 216h32" stroke="#fff" stroke-width="2.5"/>
<rect x="232" y="222" width="28" height="42" rx="9" fill="#0A0A0A"/>
<path d="M247.500 230l-8 11h5.500l-1.500 8 8.500-11h-5.500z" fill="#fff"/>
<circle cx="246" cy="257" r="2.800" fill="#16A34A"/>
''';

const String _cable = '''
<path d="M246 264c0 34-22 40-32 24s-6-24-15-24" fill="none" stroke="#8E8E93" stroke-width="4" stroke-linecap="round"/>
''';

const String _car = '''
<g>
<path d="M52 298c-5 0-8-4-8-9v-18c0-9 6-15 15-17l20-4 20-24c5-6 11-9 19-9h32c9 0 16 4 21 11l15 22 5 3c5 3 7 7 7 13v23c0 5-3 9-8 9z" fill="#F2F2F2"/>
<path d="M92 249l15-18c3-4 7-6 12-6h13v24zM140 225h11c6 0 11 3 14 8l10 16h-35z" fill="#2A2A2F"/>
<path d="M46 268h12a5 5 0 0 1 0 10H44z" fill="#BDBDBD"/>
<path d="M134 258h12" stroke="#BDBDBD" stroke-width="3" stroke-linecap="round"/>
<g>
<circle cx="82" cy="298" r="17" fill="#0A0A0A"/>
<circle cx="82" cy="298" r="8" fill="#8E8E93"/>
<circle cx="164" cy="298" r="17" fill="#0A0A0A"/>
<circle cx="164" cy="298" r="8" fill="#8E8E93"/>
</g>
</g>
''';

const String _man = '''
<g>
<path d="M14 312l4-52h22l4 52h-10l-5-34-5 34z" fill="#55555C"/>
<path d="M12 222c0-9 7-14 17-14s17 5 17 14v42H12z" fill="#FFFFFF"/>
<path d="M16 222l-3 30" stroke="#D9D9D9" stroke-width="9" stroke-linecap="round"/>
<circle cx="29" cy="190" r="13" fill="#B07A56"/>
<path d="M15 190c-2-14 6-20 15-20 9 0 14 6 13 14-9 1-14-1-18-5-2 5-5 8-10 11z" fill="#2A2A2F"/>
<path d="M31 195c2 2 5 2 7 0" stroke="#5A3A26" stroke-width="1.800" fill="none" stroke-linecap="round"/>
<circle cx="36" cy="188" r="1.500" fill="#2A2A2F"/>
</g>
''';

const String _arm = '''
<path d="M41 220l17-22" stroke="#FFFFFF" stroke-width="10" stroke-linecap="round"/>
<circle cx="61" cy="193" r="5.500" fill="#B07A56"/>
''';

const String _bolt = '''
<g>
<path d="M118 142h38a17 17 0 0 1 0 34h-13l-7 9-7-9h-11a17 17 0 0 1 0-34z" fill="#fff"/>
<path d="M139 149l-9 12h6l-1.500 8 9.500-12h-6z" fill="#0A0A0A"/>
</g>
''';
