// lib/widgets/pb_glows.dart
import 'package:flutter/widgets.dart';

/// Previously drew soft brand glows. The design is now plain, with no
/// glow, so this simply returns its child. The name is kept so existing
/// screens keep compiling.
class PbGlowBackdrop extends StatelessWidget {
  const PbGlowBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}