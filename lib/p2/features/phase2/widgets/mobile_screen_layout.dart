// lib/features/phase2/widgets/mobile_screen_layout.dart
import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart' show PbColors;
import '../../../core/theme/tokens.dart';
import 'onboarding_header.dart';
import 'onboarding_progress.dart';

class MobileScreenLayout extends StatelessWidget {
  final int step;
  final String title, desc;
  final Widget child;
  final Widget? cta;
  final VoidCallback? onBack;

  const MobileScreenLayout({
    super.key,
    required this.step,
    required this.title,
    required this.desc,
    required this.child,
    this.cta,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PbColors.sheet,
      body: Stack(children: [
        Positioned(top: -130, right: -110, child: _Glow(Tk.primary.withValues(alpha: 0.10), 340)),
        Positioned(top: -90, right: 50, child: _Glow(Tk.purple.withValues(alpha: 0.09), 290)),
        SafeArea(
          child: Column(children: [
            OnboardingHeader(step: step, onBack: onBack),
            Padding(
              padding: const EdgeInsets.fromLTRB(Tk.padH, 10, Tk.padH, 0),
              child: OnboardingProgress(step: step),
            ),
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(Tk.padH, 22, Tk.padH, 24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: Ts.h1),
                  const SizedBox(height: 6),
                  Text(desc, style: Ts.body.copyWith(color: Tk.text2)),
                  const SizedBox(height: Tk.gapSection),
                  child,
                ]),
              ),
            ),
            if (cta != null)
              Container(
                width: double.infinity,
                color: PbColors.sheet,
                padding: const EdgeInsets.fromLTRB(Tk.padH, 10, Tk.padH, 16),
                child: cta,
              ),
          ]),
        ),
      ]),
    );
  }
}

class _Glow extends StatelessWidget {
  final Color color;
  final double size;
  const _Glow(this.color, this.size);

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
          ),
        ),
      );
}
