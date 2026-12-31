import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/tour/host_scene.dart';
import 'package:powerbunkhost/features/tour/tour_overlay.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';

/// The hello before the first tip. It asks the one thing the app needs to
/// know: are you here to find a charger, or to share yours?
class WelcomeCard extends StatelessWidget {
  const WelcomeCard({
    super.key,
    required this.onSkip,
    required this.onFind,
    required this.onShare,
  });

  final VoidCallback onSkip;
  final VoidCallback onFind;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    // Small phone or large text: the words matter more than the picture.
    final double room =
        MediaQuery.sizeOf(context).height /
        (MediaQuery.textScalerOf(context).scale(16) / 16);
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
          // Scrolls when it doesn't fit; the choices stay.
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (room > 600)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(PbRadii.row),
                      child: const AspectRatio(
                        aspectRatio: 334 / 196,
                        child: HostScene(),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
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
                    padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                    child: Text(
                      'What would you like to do?',
                      style: PbText.body.copyWith(height: 1.45),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 0),
            child: Column(
              children: [
                _Choice(
                  icon: LucideIcons.mapPin300,
                  title: 'Find a charger',
                  showDetail: room > 460,
                  detail: 'Near you, or on your trip',
                  filled: true,
                  onTap: onFind,
                ),
                const SizedBox(height: 10),
                _Choice(
                  icon: LucideIcons.housePlug300,
                  title: 'Share my charger',
                  showDetail: room > 460,
                  detail: 'List your charger and earn',
                  onTap: onShare,
                ),
                const SizedBox(height: 6),
                TourButton(
                  label: 'Skip',
                  onTap: onSkip,
                  look: TourLook.text,
                  big: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
    required this.showDetail,
    this.filled = false,
  });

  final IconData icon;
  final String title;
  final String detail; // always read out, shown if there is room
  final bool showDetail;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final Color ink = filled ? PbColors.onBrand : PbColors.ink;
    return Semantics(
      button: true,
      label: '$title. $detail',
      excludeSemantics: true,
      onTap: onTap,
      child: PbPressable(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.fromLTRB(18, 11, 16, 11),
          decoration: BoxDecoration(
            color: filled ? PbColors.brand : PbColors.tipSoft,
            borderRadius: BorderRadius.circular(PbRadii.row),
          ),
          child: Row(
            children: [
              Icon(icon, size: 24, color: ink),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: PbText.button.copyWith(fontSize: 16.5, color: ink),
                    ),
                    if (showDetail) ...[
                      const SizedBox(height: 2),
                      Text(
                        detail,
                        style: PbText.bodySmall.copyWith(
                          fontSize: 14,
                          color: filled
                              ? PbColors.onBrand.withValues(alpha: 0.78)
                              : PbColors.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(LucideIcons.chevronRight300, size: 20, color: ink),
            ],
          ),
        ),
      ),
    );
  }
}
