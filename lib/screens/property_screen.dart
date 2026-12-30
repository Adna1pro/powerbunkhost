// lib/screens/property_screen.dart
import 'package:flutter/material.dart';
import 'package:powerbunkhost/p2/features/phase2/data/photo_store.dart';
import 'package:powerbunkhost/state/onboarding_state.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:powerbunkhost/widgets/pb_screen_layout.dart';
import 'package:powerbunkhost/widgets/pb_tip.dart';
import 'package:powerbunkhost/widgets/selection_card.dart';
import 'package:provider/provider.dart';

class PropertyScreen extends StatelessWidget {
  const PropertyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<OnboardingState>();

    return PbScreenLayout(
      step: 1,
      title: 'Home or business?',
      description: 'Where is this charger?',
      onBack: s.back,
      ctaVisible: s.property != null,
      cta: PbButton(
        label: 'Continue',
        onPressed: () => s.goTo(OnboardingStep.facility),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectionCard(
            imageAsset: 'assets/house.jpg',
            imageAlignment: const Alignment(0, 0.1),
            title: 'Home',
            description: 'Your house or your own parking spot',
            selected: s.property == PropertyType.individual,
            onTap: () => s.selectProperty(PropertyType.individual),
          ),
          SelectionCard(
            imageAsset: 'assets/restaurant.jpg',
            title: 'Business',
            description: 'A shop, restaurant, office or other place',
            selected: s.property == PropertyType.commercial,
            onTap: () => s.selectProperty(PropertyType.commercial),
          ),
          if (s.propertyChanged) ...[
            const SizedBox(height: 16),
            PbTip(
              s.property == PropertyType.commercial
                  ? "This was a home charger. We'll ask for the price, hours"
                        '${kHostPhotos ? ', photos' : ''} and place details '
                        'again.'
                  : "This was a business charger. We'll ask for the price, "
                        'hours${kHostPhotos ? ', photos' : ''} and place '
                        'details again.',
            ),
          ],
        ],
      ),
    );
  }
}