// lib/features/charge/station_facets.dart
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/services/search_intent.dart' show kOperators;

/// What the filters know about a station, worked out from the data we
/// have. Each option says where its answer comes from, so the Filters
/// screen never promises more than the data can give.

/// A plug in the Filters grid. [id] is spelled like Station.connectors.
class PlugKind {
  const PlugKind(this.id, this.label, this.sub);

  final String id;
  final String label;
  final String sub;
}

const List<PlugKind> kPlugKinds = [
  PlugKind('CCS2', 'CCS2', 'DC'),
  PlugKind('Type 2', 'Type 2', 'AC'),
  PlugKind('CHAdeMO', 'CHAdeMO', 'DC'),
  PlugKind('GB/T', 'Bharat DC', 'GB/T'),
  PlugKind('3-pin', '3-pin', 'Bharat AC'),
  PlugKind('Type 1', 'Type 1', 'AC'),
  PlugKind('CCS1', 'CCS1', 'DC'),
  PlugKind('Tesla', 'Tesla', 'NACS'),
];

/// A choice with an icon (vehicle, place).
class FacetOption {
  const FacetOption(this.id, this.label, this.icon);

  final String id;
  final String label;
  final IconData icon;
}

const List<String> kAccessKinds = ['public', 'restricted', 'private'];

String accessLabel(String a) => switch (a) {
  'restricted' => 'Restricted',
  'private' => 'Private',
  _ => 'Public',
};

/// Not stated = public: almost every listed charger is.
String accessOf(Station s) => s.access ?? 'public';

const List<FacetOption> kVehicleKinds = [
  FacetOption('bike', 'Bikes & scooters', LucideIcons.bike300),
  FacetOption('three', '3-wheelers', LucideIcons.carTaxiFront300),
  FacetOption('car', 'Cars & SUVs', LucideIcons.car300),
  FacetOption('bus', 'Buses & trucks', LucideIcons.bus300),
];

const Set<String> _carPlugs = {
  'CCS2',
  'Type 2',
  'CHAdeMO',
  'GB/T',
  'Type 1',
  'CCS1',
  'Tesla',
};
final RegExp _heavy = RegExp(
  r'\b(bus|buses|truck|trucks|depot|fleet|logistics)\b',
);

/// Which vehicles can use it, worked out from its plugs (and power).
Set<String> vehiclesOf(Station s) {
  final Set<String> out = {};
  final List<String> c = s.connectors;
  if (c.contains('3-pin') || c.contains('LECCS')) out.addAll(['bike', 'three']);
  if (c.any(_carPlugs.contains)) out.add('car');
  if ((c.contains('CCS2') && (s.kwMax ?? 0) >= 120) ||
      _heavy.hasMatch(s.name.toLowerCase())) {
    out.add('bus');
  }
  return out;
}

const List<FacetOption> kPlaceKinds = [
  FacetOption('mall', 'Mall', LucideIcons.shoppingBag300),
  FacetOption('hotel', 'Hotel', LucideIcons.bedDouble300),
  FacetOption('food', 'Food & café', LucideIcons.coffee300),
  FacetOption('fuel', 'Fuel station', LucideIcons.fuel300),
  FacetOption('office', 'Office & tech park', LucideIcons.building2300),
  FacetOption('hospital', 'Hospital', LucideIcons.hospital300),
  FacetOption('transit', 'Metro & rail', LucideIcons.trainFront300),
  FacetOption('airport', 'Airport', LucideIcons.plane300),
  FacetOption('parking', 'Parking', LucideIcons.squareParking300),
  FacetOption('highway', 'Highway', LucideIcons.route300),
];

final Map<String, RegExp> _placeWords = {
  'mall': RegExp(
    r'\b(mall|malls|marketcity|market city|nexus|forum|lulu|express avenue|'
    r'vr chennai|inorbit|dlf mall|shopping cent(er|re)|hypermarket)\b',
  ),
  'hotel': RegExp(
    r'\b(hotel|hotels|resort|resorts|inn|residency|suites|marriott|hyatt|'
    r'taj|itc|radisson|novotel|hilton|ibis|lemon tree|accord|westin|'
    r'courtyard|holiday inn|oyo|lodge)\b',
  ),
  'food': RegExp(
    r'\b(restaurant|restaurants|cafe|café|coffee|food court|dhaba|'
    r'bakery|starbucks|mcdonald s|mcdonalds|kfc|burger king|biryani|'
    r'a2b|adyar ananda bhavan|saravana bhavan|sangeetha|haldiram s?|'
    r'domino s?|pizza)\b',
  ),
  'fuel': RegExp(
    r'\b(petrol|petroleum|fuel|fuels|indian oil|iocl|ioc|hpcl|bpcl|'
    r'bharat petroleum|hindustan petroleum|shell|nayara|jio bp|jio-bp|'
    r'filling station|petrol bunk|bunk|cng)\b',
  ),
  'office': RegExp(
    r'\b(tech park|techpark|it park|sez|office|offices|business park|'
    r'corporate|campus|technopark|tidel|dlf|olympia|rmz|prestige tech|'
    r'workspace|cowork)\b',
  ),
  'hospital': RegExp(r'\b(hospital|hospitals|clinic|medical|healthcare)\b'),
  'transit': RegExp(
    r'\b(metro|railway|rail station|train station|bus stand|bus terminus|'
    r'cmbt|terminal station)\b',
  ),
  'airport': RegExp(r'\b(airport|aerodrome|airways)\b'),
  'parking': RegExp(r'\b(parking|car park|multi level|multilevel|mlcp)\b'),
  'highway': RegExp(
    r'\b(highway|expressway|nh ?\d{1,3}|toll|bypass|food plaza|'
    r'highway plaza|ecr|gst road)\b',
  ),
};

final Expando<Set<String>> _placeCache = Expando<Set<String>>('places');
final Expando<String> _netCache = Expando<String>('network');

/// Where it is (mall, hotel, …), from its name and address. ESTIMATE:
/// Open Charge Map and Google don't list amenities for chargers.
Set<String> placesOf(Station s) {
  final Set<String>? hit = _placeCache[s];
  if (hit != null) return hit;
  final String t = '${s.name} ${s.address} ${s.operator ?? ''}'
      .toLowerCase()
      .replaceAll(RegExp(r"[^a-z0-9é -]"), ' ');
  final Set<String> out = {
    for (final MapEntry<String, RegExp> e in _placeWords.entries)
      if (e.value.hasMatch(t)) e.key,
  };
  _placeCache[s] = out;
  return out;
}

const String kPowerbunkNetwork = 'Powerbunk';

final List<String> _opKeys = kOperators.keys.toList()
  ..sort((a, b) => b.length.compareTo(a.length));

/// The network that runs it: "Tata Power", "Statiq", "Powerbunk", or the
/// operator named in the data. Null when unknown.
String? networkOf(Station s) {
  if (s.isPowerbunk) return kPowerbunkNetwork;
  final String? hit = _netCache[s];
  if (hit != null) return hit.isEmpty ? null : hit;
  final String t =
      ' ${'${s.operator ?? ''} ${s.name}'.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')} '
          .replaceAll(RegExp(r'\s+'), ' ');
  String out = '';
  for (final String k in _opKeys) {
    if (t.contains(' $k ')) {
      out = kOperators[k]!;
      break;
    }
  }
  if (out.isEmpty) {
    final String op = (s.operator ?? '').trim();
    if (op.isNotEmpty && !op.startsWith('(')) out = op;
  }
  _netCache[s] = out;
  return out.isEmpty ? null : out;
}

/// Live: a free port now (Google), or a Powerbunk host taking requests.
/// Unknown = false.
bool isFreeNow(Station s, [DateTime? now]) {
  if (s.freeNow != null && (s.freeOf ?? 0) > 0) return s.freeNow! > 0;
  if (s.isPowerbunk) {
    return s.accepting &&
        !s.busy &&
        s.hours?.isOpenAt(now ?? DateTime.now()) != false;
  }
  return false;
}

/// Open right now? Null = we don't know (most public chargers are 24×7).
bool? isOpenNow(Station s, [DateTime? now]) {
  if (s.hours != null) return s.hours!.isOpenAt(now ?? DateTime.now());
  return s.openNow;
}
