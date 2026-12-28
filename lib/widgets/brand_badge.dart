import 'package:flutter/material.dart';
import 'package:powerbunkhost/core/tokens.dart';

/// Brand logos come from Brandfetch's logo CDN (free tier, licensed for
/// showing company logos in apps; images must be loaded from their CDN,
/// not stored). Set BRANDFETCH_CLIENT_ID in env.json. Without it, or for a
/// brand it doesn't know, the badge shows the brand's initials.
const String _clientId = String.fromEnvironment('BRANDFETCH_CLIENT_ID');

/// Brand → website, for the logo lookup. Only domains we're sure of: a
/// wrong one would show another company's logo.
const Map<String, String> kBrandDomains = {
  // Cars
  'Tata': 'tatamotors.com',
  'Mahindra': 'mahindra.com',
  'MG': 'mgmotor.co.in',
  'Hyundai': 'hyundai.com',
  'Kia': 'kia.com',
  'Maruti Suzuki': 'marutisuzuki.com',
  'BYD': 'byd.com',
  'Toyota': 'toyota.com',
  'Honda': 'honda.com',
  'Citroen': 'citroen.com',
  'VinFast': 'vinfastauto.com',
  'Tesla': 'tesla.com',
  'BMW': 'bmw.com',
  'Mercedes-Benz': 'mercedes-benz.com',
  'Audi': 'audi.com',
  'Jaguar': 'jaguar.com',
  'Land Rover': 'landrover.com',
  'Lotus': 'lotuscars.com',
  'MINI': 'mini.com',
  'Porsche': 'porsche.com',
  'Rolls-Royce': 'rolls-roycemotorcars.com',
  'Volvo': 'volvocars.com',
  'Lexus': 'lexus.com',
  'Maserati': 'maserati.com',
  // Two-wheelers
  'Ola': 'olaelectric.com',
  'TVS': 'tvsmotor.com',
  'Bajaj': 'bajajauto.com',
  'Ather': 'atherenergy.com',
  'Hero Vida': 'vidaworld.com',
  'Hero Electric': 'heroelectric.in',
  'Suzuki': 'globalsuzuki.com',
  'Simple': 'simpleenergy.in',
  'River': 'rideriver.com',
  'Ultraviolette': 'ultraviolette.com',
  'Revolt': 'revoltmotors.com',
  'Okinawa': 'okinawascooters.com',
  'Pure EV': 'pureev.in',
  'BGauss': 'bgauss.com',
  'Kinetic Green': 'kineticgreen.com',
  'Okaya': 'okayaev.com',
  'Komaki': 'komaki.in',
  'Lectrix': 'lectrixev.com',
  'Oben': 'obenev.com',
  'Matter': 'matter.in',
  'Raptee': 'raptee.com',
  'Tork': 'torkmotors.com',
  'Yulu': 'yulu.bike',
  'Vespa': 'vespa.com',
  // Three-wheelers, vans and trucks
  'Piaggio': 'piaggio.com',
  'Euler': 'eulermotors.com',
  'Altigreen': 'altigreen.com',
  'Omega Seiki': 'omegaseikimobility.com',
  'Switch': 'switchmobilityev.com',
  'Eicher': 'eicher.in',
  'Ashok Leyland': 'ashokleyland.com',
  'Olectra': 'olectra.com',
};

/// Logo URL for [brand], or null when we can't look it up.
String? brandLogoUrl(String brand, {int px = 128}) {
  final String? d = kBrandDomains[brand];
  if (_clientId.isEmpty || d == null) return null;
  return 'https://cdn.brandfetch.io/$d/h/$px/w/$px/fallback/404/icon.png'
      '?c=$_clientId';
}

/// "TP" for Tata Power, "M" for Mahindra.
String brandInitials(String brand) {
  final List<String> w = brand
      .split(RegExp(r'[\s\-]+'))
      .where((x) => x.isNotEmpty && RegExp(r'[A-Za-z0-9]').hasMatch(x[0]))
      .toList();
  if (w.isEmpty) return '?';
  if (w.length == 1) {
    return w.first.length <= 3 && w.first == w.first.toUpperCase()
        ? w.first
        : w.first[0].toUpperCase();
  }
  return (w[0][0] + w[1][0]).toUpperCase();
}

/// A round brand badge: the logo when we have one, else initials.
class BrandBadge extends StatelessWidget {
  const BrandBadge({
    super.key,
    required this.brand,
    this.size = 48,
    this.selected = false,
  });

  final String brand;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final String? url = brandLogoUrl(
      brand,
      px: (size * MediaQuery.devicePixelRatioOf(context)).round(),
    );
    // Scales down to fit, so "BMW" never wraps onto two lines. (V1)
    final Widget initials = Padding(
      padding: EdgeInsets.all(size * 0.14),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          brandInitials(brand),
          style: TextStyle(
            fontFamily: PbText.family,
            fontSize: size * (brandInitials(brand).length > 2 ? 0.26 : 0.32),
            fontWeight: FontWeight.w600,
            letterSpacing: -0.2,
            color: PbColors.ink,
          ),
          maxLines: 1,
        ),
      ),
    );
    return Semantics(
      label: brand,
      child: Container(
        width: size,
        height: size,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          // One neutral style for logos and initials alike. (V2)
          color: PbColors.white,
          shape: BoxShape.circle,
          // A soft lift so the badge reads as a button.
          boxShadow: const [
            BoxShadow(
              color: Color(0x14000000),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        // Ring drawn on top, so a logo that fills the circle never hides it.
        foregroundDecoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? PbColors.brand : PbColors.line,
            width: selected ? 2 : 1,
          ),
        ),
        child: url == null
            ? initials
            : SizedBox.expand(
                // The logo fills the circle edge to edge; the circle clips
                // the square icon's corners.
                child: Image.network(
                  url,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => initials,
                  // Blank while the logo loads, so initials don't flash
                  // before it. (V3)
                  frameBuilder: (_, child, frame, sync) =>
                      frame == null && !sync ? const SizedBox.shrink() : child,
                ),
              ),
      ),
    );
  }
}
