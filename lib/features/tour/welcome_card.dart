import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/tour/host_scene.dart';
import 'package:powerbunkhost/features/tour/tour_overlay.dart';

/// The hello before the first tip.
class WelcomeCard extends StatelessWidget {
  const WelcomeCard({
    super.key,
    required this.tips,
    required this.onSkip,
    required this.onStart,
  });

  final int tips;
  final VoidCallback onSkip;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 420),
      decoration: BoxDecoration(
        color: PbColors.tip,
        borderRadius: BorderRadius.circular(32),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Scrolls on small phones with large text; the buttons stay.
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(PbRadii.row),
                    child: const AspectRatio(
                      aspectRatio: 334 / 196,
                      child: HostScene(),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 18, 10, 0),
                    child: Text(
                      'Welcome to Powerbunk',
                      style: PbText.h1.copyWith(
                        fontSize: 25,
                        letterSpacing: -0.875,
                        color: PbColors.ink,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
                    child: Text(
                      'Find a charger for your EV, or share your own and '
                      'earn. Here are $tips quick tips.',
                      style: PbText.body.copyWith(height: 1.45),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 18, 10, 6),
            child: Row(
              children: [
                Expanded(
                  flex: 10,
                  child: TourButton(
                    label: 'Skip',
                    onTap: onSkip,
                    look: TourLook.soft,
                    big: true,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 17,
                  child: TourButton(
                    label: 'Show me',
                    onTap: onStart,
                    big: true,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
