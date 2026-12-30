/// Understands what a driver typed, on the phone and instantly:
///   "show fast CCS2 chargers near Adyar" → fast, CCS2, place "Adyar"
///   "Tata Power Velachery"               → operator, place "Velachery"
///   "chargers near me"                   → near me
///   "to Guindy", "Guindy to OMR"         → a route
///   "chargers on my way to Bangalore"    → a route
/// Only the place words ever go to Google, so Google is asked the right
/// question ("Adyar"), not the whole sentence.
class SearchIntent {
  const SearchIntent({
    required this.raw,
    this.place = '',
    this.routeFrom = '',
    this.route = false,
    this.nearMe = false,
    this.aboutChargers = false,
    this.fast = false,
    this.minKw,
    this.plugs = const [],
    this.operator,
    this.freeNow = false,
    this.openNow = false,
    this.sort,
    this.minRating,
    this.places = const {},
    this.vehicles = const {},
  });

  final String raw;

  /// The place words, as typed ("Adyar", "Phoenix mall"); '' = none.
  final String place;

  /// Route start for "X to Y" ('' = from my location).
  final String routeFrom;
  final bool route;
  final bool nearMe;
  final bool aboutChargers;
  final bool fast;
  final double? minKw;
  final List<String> plugs;
  final String? operator;

  /// "available", "free now".
  final bool freeNow;

  /// "open now", "24 hours".
  final bool openNow;

  /// 'cheapest', 'rating', 'fastest' or 'nearest' (null = best match).
  final String? sort;

  /// "top rated" = 4.
  final double? minRating;

  /// Place kinds ("malls" → 'mall') and vehicle kinds ("bike" → 'bike'),
  /// ids from features/charge/station_facets.dart.
  final Set<String> places;
  final Set<String> vehicles;

  bool get hasFilters =>
      fast ||
      minKw != null ||
      plugs.isNotEmpty ||
      operator != null ||
      freeNow ||
      openNow ||
      minRating != null ||
      places.isNotEmpty ||
      vehicles.isNotEmpty;

  /// "Fast CCS2 chargers near Adyar", "Route to Guindy", "Chargers near you".
  String get label {
    final String what = [
      if (sort == 'cheapest') 'cheapest',
      if (sort == 'fastest') 'fastest',
      if (minRating != null) 'top rated',
      if (freeNow) 'available',
      if (openNow) 'open',
      if (fast) 'fast',
      if (minKw != null) '${minKw!.round()}+ kW',
      ...plugs,
      if (operator != null) operator!,
      for (final String v in vehicles) _vehicleWord[v] ?? v,
      'chargers',
      if (places.isNotEmpty)
        'at ${places.map((p) => _placeWord[p] ?? p).join(' & ')}',
    ].join(' ');
    final String w = what[0].toUpperCase() + what.substring(1);
    if (route) {
      return routeFrom.isEmpty
          ? 'Route to $place'
          : 'Route from $routeFrom to $place';
    }
    if (place.isNotEmpty) return '$w near $place';
    return '$w near you';
  }
}

const Map<String, String> _vehicleWord = {
  'bike': 'bike',
  'three': '3-wheeler',
  'car': 'car',
  'bus': 'bus & truck',
};

const Map<String, String> _placeWord = {
  'mall': 'malls',
  'hotel': 'hotels',
  'food': 'cafés',
  'fuel': 'fuel stations',
  'office': 'offices',
  'hospital': 'hospitals',
  'transit': 'metro & rail',
  'airport': 'airports',
  'parking': 'parking',
  'highway': 'highways',
};

/// Plural words, or "a mall": a kind of place, not a named one
/// ("Phoenix mall" stays a place to search for).
final List<(RegExp, String)> _placeKinds = [
  (RegExp(r' (malls|(?:a|any) mall|shopping malls) '), 'mall'),
  (RegExp(r' (hotels|(?:a|any) hotel|resorts) '), 'hotel'),
  (
    RegExp(
      r' (restaurants|cafes|cafe s|coffee shops|(?:a|any) (?:cafe|restaurant)) ',
    ),
    'food',
  ),
  (
    RegExp(
      r' (petrol bunks|petrol pumps|fuel stations|petrol stations|(?:a|any) petrol bunk) ',
    ),
    'fuel',
  ),
  (RegExp(r' (offices|tech parks|it parks) '), 'office'),
  (RegExp(r' (hospitals) '), 'hospital'),
  (RegExp(r' (metro stations|railway stations|train stations) '), 'transit'),
  (RegExp(r' (airports) '), 'airport'),
  (RegExp(r' (parking lots|car parks|(?:a|any) parking) '), 'parking'),
  (RegExp(r' (highways|on the highway|on highway|highway) '), 'highway'),
];

final List<(RegExp, String)> _vehicleKinds = [
  (
    RegExp(
      r' (bike|bikes|scooter|scooters|two wheelers?|2 wheelers?|2w|ev bike|e bike) ',
    ),
    'bike',
  ),
  (
    RegExp(
      r' (autos|auto rickshaws?|three wheelers?|3 wheelers?|3w|rickshaws?|e rickshaws?) ',
    ),
    'three',
  ),
  // Not "bus" alone: "CMBT bus stand" is a place.
  (RegExp(r' (buses|trucks|lorries|for (?:a )?(?:bus|truck|lorry)) '), 'bus'),
  (RegExp(r' (car|cars|suv|suvs) '), 'car'),
];

const Map<String, String> _plugWords = {
  'ccs2': 'CCS2',
  'ccs 2': 'CCS2',
  'ccs': 'CCS2',
  'type 2': 'Type 2',
  'type2': 'Type 2',
  'chademo': 'CHAdeMO',
  'gbt': 'GB/T',
  'gb t': 'GB/T',
  'bharat dc': 'GB/T',
  '3 pin': '3-pin',
  '3pin': '3-pin',
  '15a': '3-pin',
  '15 amp': '3-pin',
  'socket': '3-pin',
  'plug point': '3-pin',
};

/// Operators drivers search by. Longest names first when matching.
const Map<String, String> kOperators = {
  'tata power': 'Tata Power',
  'statiq': 'Statiq',
  'chargezone': 'ChargeZone',
  'charge zone': 'ChargeZone',
  'zeon': 'Zeon',
  'jio bp': 'Jio-bp',
  'jiobp': 'Jio-bp',
  'indian oil': 'Indian Oil',
  'iocl': 'Indian Oil',
  'bpcl': 'BPCL',
  'hpcl': 'HPCL',
  'ather grid': 'Ather Grid',
  'ather': 'Ather Grid',
  'glida': 'Glida',
  'fortum': 'Glida',
  'kazam': 'Kazam',
  'relux': 'Relux',
  'electreefi': 'ElectreeFi',
  'tesla': 'Tesla',
  'powerbunk': 'Powerbunk',
  'tangedco': 'TANGEDCO',
  'tneb': 'TANGEDCO',
  'bescom': 'BESCOM',
};

const Set<String> _chargerWords = {
  'charger',
  'chargers',
  'charging',
  'charge',
  'station',
  'stations',
  'ev',
  'evs',
  'point',
  'points',
  'plug',
  'plugs',
  'spot',
  'spots',
  'hub',
};

const Set<String> _fastWords = {
  'fast',
  'rapid',
  'quick',
  'dc',
  'superfast',
  'ultra',
  'supercharger',
};

const Set<String> _filler = {
  'show',
  'find',
  'search',
  'me',
  'the',
  'a',
  'an',
  'any',
  'some',
  'all',
  'near',
  'nearby',
  'around',
  'in',
  'at',
  'close',
  'closest',
  'nearest',
  'for',
  'my',
  'best',
  'good',
  'available',
  'open',
  'now',
  'please',
  'where',
  'is',
  'are',
  'can',
  'i',
  'get',
  'with',
  'within',
  'of',
  'list',
  'top',
  'locate',
  'which',
  'what',
  'there',
  'by',
  'area',
  'areas',
  'from',
  'whats',
  'here',
  'want',
  'need',
  'looking',
  'look',
  'give',
  'only',
  'just',
};

final RegExp _kw = RegExp(r'\b(\d{1,3})\s*kw\b');
final RegExp _routeStart = RegExp(
  r'^(?:route|routes|directions?|navigate|navigation|take me|go|drive|way|on the way|chargers on the way|charging on the way|en route)\s+to\s+(.+)$',
);

/// "fast chargers on my way to Bangalore", "along the route from A to B".
/// What comes before it says which chargers, never where the trip starts.
final RegExp _onTheWay = RegExp(
  r'^(.*?)\b(?:on|along|in|near)\s+(?:my|the|our)\s+'
  r'(?:way|route|trip|drive|road|journey)\s+(?:from\s+(.+?)\s+)?to\s+(.+)$',
);

/// "Bangalore, show me chargers on the way".
final RegExp _wayAfter = RegExp(
  r'\s+(?:and\s+)?(?:show|find|give|with)?(?:\s+me)?(?:\s+the)?\s*'
  r'((?:\w+\s+)?(?:chargers|charging(?:\s+(?:stations|points))?))\s+'
  r'(?:on|along)\s+(?:my|the)\s+(?:way|route)$',
);
final RegExp _fromTo = RegExp(r'^(?:from\s+)?(.+?)\s+to\s+(.+)$');

String _title(String s) => s
    .split(' ')
    .where((w) => w.isNotEmpty)
    .map((w) => w[0].toUpperCase() + w.substring(1))
    .join(' ');

SearchIntent parseSearch(String input) {
  String q = ' ${input.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')} '
      .replaceAll(RegExp(r'\s+'), ' ');

  double? minKw;
  final Match? kw = _kw.firstMatch(q);
  if (kw != null) {
    minKw = double.tryParse(kw.group(1)!);
    q = q.replaceFirst(kw.group(0)!, ' ');
  }

  final List<String> plugs = [];
  for (final MapEntry<String, String> e in _plugWords.entries) {
    if (q.contains(' ${e.key} ')) {
      if (!plugs.contains(e.value)) plugs.add(e.value);
      q = q.replaceAll(' ${e.key} ', ' ');
    }
  }

  String? op;
  final List<String> ops = kOperators.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final String k in ops) {
    if (q.contains(' $k ')) {
      op = kOperators[k];
      q = q.replaceAll(' $k ', ' ');
      break;
    }
  }

  bool take(RegExp r) {
    if (!r.hasMatch(q)) return false;
    q = q.replaceAll(r, ' ');
    return true;
  }

  final bool freeNow = take(
    RegExp(
      r' (available|available now|free now|free right now|vacant|not busy) ',
    ),
  );
  final bool openNow = take(
    RegExp(
      r' (open now|open right now|open|24 hours|24 hrs|24x7|24 7|24 by 7) ',
    ),
  );
  String? sort;
  double? minRating;
  if (take(RegExp(r' (cheapest|cheap|low cost|lowest price|affordable) '))) {
    sort = 'cheapest';
  }
  if (take(RegExp(r' (top rated|highly rated|best rated|best) '))) {
    sort = 'rating';
    minRating = 4;
  }
  if (take(RegExp(r' (fastest) '))) sort = 'fastest';
  final Set<String> places = {
    for (final (RegExp r, String id) in _placeKinds)
      if (take(r)) id,
  };
  final Set<String> vehicles = {
    for (final (RegExp r, String id) in _vehicleKinds)
      if (take(r)) id,
  };

  final bool nearMe = RegExp(
    r' (near me|nearby|around me|close to me|closest|nearest|near here) ',
  ).hasMatch(q);
  q = q.replaceAll(RegExp(r' (near me|around me|close to me|near here) '), ' ');

  // "close to Guindy" is a place, not a trip.
  q = q.replaceAll(RegExp(r' (?:close|closer|next|nearer|closest) to '), ' near ');

  // Route: "to X", "route to X", "X to Y", "chargers on my way to X".
  bool route = false;
  String from = '', to = '', which = '';
  String t = q.trim().replaceAll(RegExp(r'\s+'), ' ');
  final Match? after = _wayAfter.firstMatch(t);
  if (after != null && RegExp(r'\bto ').hasMatch(t.substring(0, after.start))) {
    which = after.group(1)!;
    t = t.substring(0, after.start);
  }
  final Match? way = _onTheWay.firstMatch(t);
  final Match? rs =
      way ??
      _routeStart.firstMatch(t) ??
      (t.startsWith('to ') ? RegExp(r'^to\s+(.+)$').firstMatch(t) : null);
  if (way != null) {
    route = true;
    which = way.group(1)!;
    from = way.group(2) ?? '';
    to = way.group(3)!;
  } else if (rs != null) {
    route = true;
    to = rs.group(rs.groupCount)!;
  } else {
    final Match? ft = _fromTo.firstMatch(t);
    if (ft != null) {
      route = true;
      from = ft.group(1)!;
      to = ft.group(2)!;
    }
  }

  bool aboutChargers = false;
  bool fast = false;
  String clean(String s) {
    final List<String> keep = [];
    for (final String w in s.split(' ')) {
      if (w.isEmpty) continue;
      if (_chargerWords.contains(w)) {
        aboutChargers = true;
      } else if (_fastWords.contains(w)) {
        fast = true;
        aboutChargers = true;
      } else if (!_filler.contains(w) && w != 'to' && w != 'on' && w != 'the') {
        keep.add(w);
      }
    }
    return keep.join(' ');
  }

  clean(which); // "fast" and "chargers" count, the rest says nothing
  final String place = clean(route ? to : t);
  final String routeFrom = route ? clean(from) : '';
  if (plugs.isNotEmpty ||
      op != null ||
      minKw != null ||
      freeNow ||
      openNow ||
      sort != null ||
      places.isNotEmpty ||
      vehicles.isNotEmpty) {
    aboutChargers = true;
  }

  return SearchIntent(
    raw: input.trim(),
    place: _title(place),
    routeFrom: _title(routeFrom),
    route: route && place.isNotEmpty,
    nearMe: nearMe || (place.isEmpty && !route),
    aboutChargers: aboutChargers,
    fast: fast,
    minKw: minKw,
    plugs: plugs,
    operator: op,
    freeNow: freeNow,
    openNow: openNow,
    sort: sort,
    minRating: minRating,
    places: places,
    vehicles: vehicles,
  );
}
