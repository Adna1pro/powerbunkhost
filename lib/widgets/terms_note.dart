import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/brand.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/services/contact_launcher.dart';

/// "By tapping Send code you agree to …", with both links. Google Play asks
/// that people accept the terms before they post anything others can see.
class TermsNote extends StatelessWidget {
  const TermsNote({super.key, required this.action});

  /// The label of the button that means "I agree".
  final String action;

  @override
  Widget build(BuildContext context) {
    Widget link(String text, String url) => InkWell(
      onTap: () => openLink(url),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(
          text,
          style: PbText.bodySmall.copyWith(
            color: PbColors.ink,
            fontWeight: FontWeight.w600,
            decoration: TextDecoration.underline,
          ),
        ),
      ),
    );
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('By tapping $action you agree to our ', style: PbText.bodySmall),
        link('Terms of Service', kTermsUrl),
        Text(' and ', style: PbText.bodySmall),
        link('Privacy Policy', kPrivacyUrl),
      ],
    );
  }
}
