import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';

/// Small red circle on the top-right of [child]. null label = hidden.
class PbBadged extends StatelessWidget {
  const PbBadged({super.key, required this.child, required this.label});

  final Widget child;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          top: -4,
          right: -4,
          child: IgnorePointer(
            child: AnimatedScale(
              scale: label == null ? 0 : 1,
              duration: PbMotion.card,
              curve: Curves.easeOutBack,
              child: Container(
                constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                padding: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: PbColors.error,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: PbColors.cream, width: 2),
                ),
                child: Text(
                  label ?? '',
                  style: const TextStyle(
                    fontFamily: PbText.family,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    height: 1.1,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
