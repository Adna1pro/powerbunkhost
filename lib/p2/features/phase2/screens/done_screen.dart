import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_footer.dart';
import 'package:powerbunkhost/widgets/pb_motion.dart';
import '../router.dart';

/// Shown only after the answers were saved on the server.
class DoneScreen extends ConsumerWidget {
  const DoneScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: PbColors.cream,
    body: SafeArea(
      bottom: false,
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(PbSpace.screenH),
                child: Column(
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(
                        begin: pbReduceMotion(context) ? 1 : 0.6,
                        end: 1,
                      ),
                      duration: PbMotion.sheet,
                      curve: Curves.easeOutBack,
                      builder: (_, scale, child) =>
                          Transform.scale(scale: scale, child: child),
                      child: Container(
                        width: 112,
                        height: 112,
                        decoration: BoxDecoration(
                          color: PbColors.mintTint,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          LucideIcons.check300,
                          size: 52,
                          color: PbColors.mintInk,
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      "Sent! You're all done",
                      textAlign: TextAlign.center,
                      style: PbText.h1,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      "We're checking your details now. You'll see a "
                      'notification in the app when your charger is live.',
                      textAlign: TextAlign.center,
                      style: PbText.body,
                    ),
                  ],
                ),
              ),
            ),
          ),
          PbFooter(
            child: PbButton(
              label: 'Back to my chargers',
              onPressed: ref.read(exitProvider),
            ),
          ),
        ],
      ),
    ),
  );
}
