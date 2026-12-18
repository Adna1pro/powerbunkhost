// lib/features/phase2/widgets/onboarding_header.dart
import 'package:flutter/material.dart';
import '../../../core/theme/tokens.dart';
import 'wordmark.dart';

class OnboardingHeader extends StatelessWidget {
  final int step;
  final VoidCallback? onBack;
  const OnboardingHeader({super.key, required this.step, this.onBack});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Tk.padH),
        child: Row(children: [
          SizedBox(
            width: 96,
            child: Align(
              alignment: Alignment.centerLeft,
              child: GestureDetector(
                onTap: onBack ?? () => Navigator.of(context).maybePop(),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Tk.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: Tk.border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Icon(Icons.arrow_back, size: 20, color: Tk.text),
                ),
              ),
            ),
          ),
          const Expanded(child: Center(child: Wordmark())),
          SizedBox(
            width: 96,
            child: Align(
              alignment: Alignment.centerRight,
              child: Text('Step $step of 7',
                  maxLines: 1, softWrap: false, style: Ts.hint.copyWith(fontWeight: FontWeight.w500)),
            ),
          ),
        ]),
      ),
    );
  }
}
