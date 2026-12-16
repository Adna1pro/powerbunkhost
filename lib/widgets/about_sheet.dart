import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:powerbunkhost/core/brand.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/services/contact_launcher.dart';

Future<void> showAboutSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: PbColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(PbRadii.sheetTop)),
    ),
    builder: (_) => const _AboutSheet(),
  );
}

class _AboutSheet extends StatelessWidget {
  const _AboutSheet();

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.92,
      builder: (context, sc) => ListView(
        controller: sc,
        padding: EdgeInsets.zero,
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            padding: const EdgeInsets.symmetric(vertical: 32),
            decoration: BoxDecoration(
              gradient: PbColors.brandGradient,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(children: [
              Image.asset(kLogoWordWhite, height: 84),
              const SizedBox(height: 14),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 28),
                child: Text(kAppTagline,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: PbText.family, fontSize: 14.5,
                        fontWeight: FontWeight.w600, color: Colors.white)),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 22, 24, 28),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Powerbunk', style: PbText.h1),
              const SizedBox(height: 4),
              FutureBuilder<PackageInfo>(
                future: PackageInfo.fromPlatform(),
                builder: (_, s) => Text(
                  s.hasData ? 'Version ${s.data!.version} (${s.data!.buildNumber})' : ' ',
                  style: PbText.bodySmall,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'List your charger or socket, set your own timings and price, and '
                'let EV drivers find you. $kFocusArea.',
                style: PbText.body,
              ),
              const _H('Team'),
              for (final n in kTeam) Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(n, style: PbText.cardTitle),
              ),
              const _H('Credits'),
              const Text('Maps, search and places by Google Maps Platform.\n'
                  'Charger data includes information from Open Charge Map contributors.',
                  style: PbText.body),
              const _H('Links'),
              _Link('Website', () => openLink(kWebsite)),
              _Link('Privacy Policy', () => openLink(kPrivacyUrl)),
              _Link('Terms of Service', () => openLink(kTermsUrl)),
              _Link(kSupportEmail, () => emailSupport()),
              const SizedBox(height: 18),
              const Text('© 2026 Powerbunk. All rights reserved.', style: PbText.bodySmall),
              TextButton(
                onPressed: () => showLicensePage(context: context, applicationName: 'Powerbunk'),
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                child: const Text('Open-source licences',
                    style: TextStyle(fontFamily: PbText.family, color: PbColors.blue,
                        fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _H extends StatelessWidget {
  const _H(this.t);
  final String t;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 10),
        child: Text(t, style: const TextStyle(fontFamily: PbText.family, fontSize: 18,
            fontWeight: FontWeight.w800, color: PbColors.indigo)),
      );
}

class _Link extends StatelessWidget {
  const _Link(this.t, this.onTap);
  final String t;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Text(t, style: const TextStyle(fontFamily: PbText.family, fontSize: 15,
              fontWeight: FontWeight.w700, color: PbColors.blue)),
        ),
      );
}
