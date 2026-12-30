import 'dart:math' as math;

import 'package:powerbunkhost/models/station.dart';

/// A charging place Google returned near one of our stations.
class PlaceCandidate {
  const PlaceCandidate({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
  });

  final String id;
  final String name;
  final double lat;
  final double lng;
}

/// Finds the Google place that IS [s], or null when we can't be sure.
///
/// Our stations come from public lists and have no Google Place ID, so they
/// are compared by position and name. A wrong photo is worse than none, so
/// every doubt ends in null:
///  - another operator's charger is never accepted, however close;
///  - the same operator must be within 80 m, or 200 m when the place name
///    also agrees, or 40 m when the two place names differ;
///  - without a shared operator, the place name itself must agree;
///  - two places that fit equally well cancel each other out.
PlaceCandidate? matchPlace(Station s, List<PlaceCandidate> places) {
  final _Name ours = _Name.of('${s.name} ${s.operator ?? ''}');
  final Set<String> address = _words(s.address).toSet();
  final Set<String> operatorWords = _words(
    s.operator ?? '',
  ).where((w) => !_generic.contains(w)).toSet();

  final List<({PlaceCandidate place, double m, int shared})> fits = [];
  for (final PlaceCandidate p in places) {
    final double m = _metres(s.lat, s.lng, p.lat, p.lng);
    if (m > 200) continue;
    final _Name theirs = _Name.of(p.name);
    final bool sameBrand =
        ours.brands.intersection(theirs.brands).isNotEmpty ||
        // An operator we have no short names for: all of it must be there.
        (ours.brands.isEmpty &&
            operatorWords.isNotEmpty &&
            theirs.words.containsAll(operatorWords));
    if (!sameBrand && ours.brands.isNotEmpty && theirs.brands.isNotEmpty) {
      continue;
    }
    final Set<String> a = ours.words.difference(operatorWords);
    final Set<String> b = theirs.words.difference(operatorWords);
    final Set<String> shared = a.intersection(b);
    final bool ok;
    if (sameBrand) {
      final bool differ = a.isNotEmpty && b.isNotEmpty && shared.isEmpty;
      ok = m <= (shared.isNotEmpty ? 200 : (differ ? 40 : 80));
    } else {
      // Words that are also in the address ("Velachery") only name the
      // area, which its neighbours share.
      final int telling = shared
          .where((w) => w.length >= 4 && !address.contains(w))
          .length;
      ok =
          m <= 80 &&
          telling > 0 &&
          shared.length >= 0.6 * math.min(a.length, b.length);
    }
    if (ok) fits.add((place: p, m: m, shared: shared.length));
  }
  if (fits.isEmpty) return null;
  fits.sort((x, y) {
    final int byName = y.shared.compareTo(x.shared);
    return byName != 0 ? byName : x.m.compareTo(y.m);
  });
  if (fits.length > 1 &&
      fits[1].shared == fits[0].shared &&
      fits[1].m - fits[0].m < 30) {
    return null;
  }
  return fits.first.place;
}

/// A station name split into its operators and the words that tell it apart.
class _Name {
  const _Name(this.brands, this.words);

  factory _Name.of(String text) {
    String t = ' ${_words(text).join(' ')} ';
    final Set<String> brands = {};
    _brands.forEach((String brand, List<String> spellings) {
      for (final String spelling in spellings) {
        if (!t.contains(' $spelling ')) continue;
        brands.add(brand);
        t = t.replaceAll(' $spelling ', ' ');
      }
    });
    return _Name(
      brands,
      t.split(' ').where((w) => w.length > 1 && !_generic.contains(w)).toSet(),
    );
  }

  final Set<String> brands;
  final Set<String> words;
}

List<String> _words(String s) => s
    .toLowerCase()
    .split(RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true))
    .where((w) => w.isNotEmpty)
    .toList();

double _metres(double lat1, double lng1, double lat2, double lng2) {
  const double perDegree = 111320;
  final double dy = (lat2 - lat1) * perDegree;
  final double dx =
      (lng2 - lng1) * perDegree * math.cos(lat1 * math.pi / 180);
  return math.sqrt(dx * dx + dy * dy);
}

/// Operators and how their names are written, longest spelling first.
const Map<String, List<String>> _brands = {
  'chargezone': ['chargezone', 'charge zone'],
  'indianoil': ['indian oil', 'indianoil', 'iocl'],
  'bharatpetroleum': ['bharat petroleum', 'bpcl'],
  'hp': ['hindustan petroleum', 'hpcl', 'hp'],
  'ather': ['ather'],
  'bolt': ['bolt earth', 'bolt'],
  'tatapower': ['tata power', 'tatapower', 'ez charge'],
  'kseb': ['kseb'],
  'jiobp': ['jio bp', 'jiobp', 'jio'],
  'statiq': ['statiq'],
  'adani': ['adani'],
  'chargemod': ['chargemod', 'charge mod'],
  'ecoplug': ['ecoplug'],
  'electriva': ['electriva'],
  'zeon': ['zeon'],
  'bescom': ['bescom'],
  'ionage': ['ionage'],
  'yocharge': ['yocharge'],
  'glida': ['glida', 'fortum'],
  'thunderplus': ['thunderplus', 'thunder plus'],
  'evre': ['evre'],
  'goego': ['goego'],
  'goec': ['go ec', 'goec'],
  'relux': ['relux'],
  'shell': ['shell'],
  'mahindra': ['mahindra'],
  'hyundai': ['hyundai'],
  'mercedes': ['mercedes benz', 'mercedes'],
  'mg': ['mg'],
  'kazam': ['kazam'],
  'ola': ['ola'],
  'eesl': ['eesl'],
  'magenta': ['magenta', 'chargegrid'],
  'exicom': ['exicom'],
  'lioncharge': ['lion charge', 'lioncharge'],
  'vida': ['hero vida', 'vida'],
  'tesla': ['tesla'],
  'byd': ['byd'],
  'kia': ['kia'],
};

/// Words that many stations share and so say nothing about which one it is.
const Set<String> _generic = {
  'ev', 'evs', 'electric', 'electrical', 'vehicle', 'vehicles', 'car', 'cars',
  'charging', 'charger', 'chargers', 'charge', 'station', 'stations', 'point',
  'points', 'hub', 'grid', 'ec', 'fast', 'super', 'dc', 'ac', 'kw', 'pulse',
  'recharge', 'echarge', 'energy', 'energies', 'total', 'space', 'public',
  'restricted', 'private', 'the', 'and', 'of', 'at', 'in', 'near', 'by', 'to',
  'india', 'limited', 'ltd', 'pvt', 'co', 'company', 'service', 'services',
  'petrol', 'pump', 'filling', 'fuel', 'fuels', 'retail', 'outlet', 'hotel',
  'restaurant', 'mall', 'motors', 'automobiles', 'parking', 'road', 'rd',
  'street', 'highway', 'main', 'centre', 'center', 'unknown', 'operator',
};
