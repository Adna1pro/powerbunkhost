import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:powerbunkhost/models/open_hours.dart';

/// A public charging station (Open Charge Map, OpenStreetMap or manual).
/// Comes from the stations file (StationIndex) or, until 8b is finished,
/// from Firestore stations/{id}.
class Station {
  const Station({
    required this.id,
    required this.name,
    required this.address,
    required this.lat,
    required this.lng,
    required this.connectors,
    required this.ports,
    required this.kwPerPort,
    required this.kwMax,
    required this.operator,
    required this.source,
    required this.otherNames,
    this.price,
    this.hostUid,
    this.accepting = false,
    this.busy = false,
    this.hours,
    this.freeNow,
    this.freeOf,
    this.access,
    this.rating,
    this.ratingCount,
    this.openNow,
    this.unverified = false,
  });

  final String id; // ocm_<id>, osm_<n|w|r><id> or manual_<id>
  final String name;
  final String address;

  /// [address] without Google plus codes ("7M4Q+2X, Velachery" →
  /// "Velachery"). For display only; [address] is kept as stored. (M8)
  String get displayAddress => stripPlusCode(address);

  final double lat;
  final double lng;

  /// e.g. ['CCS2', 'Type 2']
  final List<String> connectors;
  final int ports;
  final List<double> kwPerPort;
  final double? kwMax;
  final String? operator;

  /// 'ocm' (Open Charge Map), 'osm' (OpenStreetMap), 'manual' or
  /// 'powerbunk' (a host's charger listed on Powerbunk, id "pb_<chargerId>").
  final String source;

  /// Powerbunk chargers only: price per kWh, owner, and live state.
  final int? price;
  final String? hostUid;
  final bool accepting; // the host takes requests now
  final bool busy; // a driver is charging there now
  final OpenHours? hours; // the host's hours (Powerbunk only)

  /// Google's live connector availability ('google' stations, when known).
  final int? freeNow;
  final int? freeOf;

  /// 'public', 'restricted' or 'private' (Open Charge Map usage type);
  /// null = not stated, treated as public.
  final String? access;

  /// Google rating 1-5 and how many people rated ('google' stations, or
  /// ones Google matched).
  final double? rating;
  final int? ratingCount;

  /// Google's "open now" (null = unknown).
  final bool? openNow;

  /// Other names of the same place (when two rows were merged).
  final List<String> otherNames;

  /// True for crawled stations whose plugs and power we could not confirm
  /// (stations file field "unverified" = 1). Shown as "PB unverified station".
  final bool unverified;

  bool get isUnverified => unverified;

  bool get isOpenChargeMap => source == 'ocm';

  /// Same station with Google's live availability added.
  Station withLive(int? free, int? of) => _copy(freeNow: free, freeOf: of);

  /// Same station with what Google knows about it (live count, rating,
  /// open now). Our own data stays.
  Station withGoogle(Station g) => _copy(
    freeNow: g.freeNow ?? freeNow,
    freeOf: g.freeNow != null ? g.freeOf : freeOf,
    rating: g.rating ?? rating,
    ratingCount: g.ratingCount ?? ratingCount,
    openNow: g.openNow ?? openNow,
  );

  Station _copy({
    int? freeNow,
    int? freeOf,
    double? rating,
    int? ratingCount,
    bool? openNow,
  }) => Station(
    id: id,
    name: name,
    address: address,
    lat: lat,
    lng: lng,
    connectors: connectors,
    ports: ports,
    kwPerPort: kwPerPort,
    kwMax: kwMax,
    operator: operator,
    source: source,
    otherNames: otherNames,
    price: price,
    hostUid: hostUid,
    accepting: accepting,
    busy: busy,
    hours: hours,
    freeNow: freeNow ?? this.freeNow,
    freeOf: freeOf ?? this.freeOf,
    access: access,
    rating: rating ?? this.rating,
    ratingCount: ratingCount ?? this.ratingCount,
    openNow: openNow ?? this.openNow,
    unverified: unverified,
  );

  bool get isPowerbunk => source == 'powerbunk';
  bool get isGoogle => source == 'google';

  /// The host's charger id (Powerbunk chargers only).
  String get chargerId => id.startsWith('pb_') ? id.substring(3) : id;

  /// "Available", "In use" or "Not taking requests" (Powerbunk only).
  String? get liveStatus {
    if (freeNow != null && freeOf != null && freeOf! > 0) {
      return freeNow == 0 ? 'All in use' : '$freeNow of $freeOf free';
    }
    if (!isPowerbunk) return null;
    if (busy) return 'In use';
    if (hours?.isOpenAt(DateTime.now()) == false) return 'Closed now';
    return accepting ? 'Available' : 'Not taking requests';
  }

  /// Free to charge right now, as far as we know. False when unknown.
  bool get isFreeNow {
    final String? l = liveStatus;
    return l != null &&
        (l == 'Available' || (l.endsWith(' free') && !l.startsWith('0 ')));
  }

  /// Every port is known to be taken.
  bool get isFull =>
      (freeNow == 0 && (freeOf ?? 0) > 0) || liveStatus == 'In use';

  bool get isOpenStreetMap => source == 'osm';

  static const Set<String> _dcTypes = {
    'CCS1',
    'CCS2',
    'CHAdeMO',
    'GB/T',
    'Tesla',
    'Bharat DC-001',
    'LEV DC',
  };
  static const Set<String> _acTypes = {
    'Type 1',
    'Type 2',
    'Type 3',
    '3-pin',
    'Bharat AC-001',
    'LEV AC',
    'IEC 60309',
  };

  /// ESTIMATE from the connector names (not confirmed by the operator).
  bool get hasDc => connectors.any(_dcTypes.contains);
  bool get hasAc => connectors.any(_acTypes.contains);

  /// "AC", "DC" or "AC + DC"; null when we cannot tell.
  String? get acDcLabel {
    if (hasAc && hasDc) return 'AC + DC';
    if (hasDc) return 'DC';
    if (hasAc) return 'AC';
    return null;
  }

  /// "60 kW", "7.4 kW", or null when unknown.
  String? get powerLabel {
    final double? k = kwMax;
    if (k == null || k <= 0) return null;
    return k == k.roundToDouble()
        ? '${k.round()} kW'
        : '${k.toStringAsFixed(1)} kW';
  }

  String get connectorsLabel => connectors.join(', ');

  /// 1, true or "true" -> true. Anything else (missing, 0, null) -> false.
  static bool _flag(Object? v) => v == true || v == 1 || v == 'true';

  static List<String> _strings(Object? v) {
    if (v is List) {
      return v
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (v is String) {
      return v
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    return const [];
  }

  /// One row of stations.v1.json. [ix] maps a field name to its position
  /// (built from the file's "fields" list). Returns null for a bad row.
  static Station? fromRow(List<dynamic> r, Map<String, int> ix) {
    Object? at(String k) {
      final int? i = ix[k];
      return (i == null || i >= r.length) ? null : r[i];
    }

    final double? lat = (at('lat') as num?)?.toDouble();
    final double? lng = (at('lng') as num?)?.toDouble();
    final Object? id = at('id');
    if (lat == null || lng == null || id == null) return null;

    final String name = (at('name')?.toString() ?? '').trim();
    final String op = (at('operator')?.toString() ?? '').trim();
    return Station(
      id: id.toString(),
      name: name.isEmpty ? 'Charging station' : name,
      address: (at('address')?.toString() ?? '').trim(),
      lat: lat,
      lng: lng,
      connectors: _strings(at('connectors')),
      ports: (at('ports') as num?)?.toInt() ?? 0,
      kwPerPort: const [],
      kwMax: (at('kwMax') as num?)?.toDouble(),
      operator: op.isEmpty ? null : op,
      source: (at('src') as String?) ?? 'ocm',
      otherNames: const [],
      unverified: _flag(at('unverified')),
    );
  }

  /// Returns null for documents we must not show (hidden, or without a
  /// position). The 248 Google documents have no lat/lng and are hidden,
  /// so they never reach the UI.
  static Station? tryFromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic>? d = doc.data();
    if (d == null) return null;
    if (d['hidden'] == true) return null;
    final double? lat = (d['lat'] as num?)?.toDouble();
    final double? lng = (d['lng'] as num?)?.toDouble();
    if (lat == null || lng == null) return null;

    List<double> numbers(Object? v) => v is List
        ? v.whereType<num>().map((e) => e.toDouble()).toList()
        : const [];

    final String name = ((d['name'] as String?) ?? '').trim();
    return Station(
      id: doc.id,
      name: name.isEmpty ? 'Charging station' : name,
      address: ((d['address'] as String?) ?? '').trim(),
      lat: lat,
      lng: lng,
      connectors: _strings(d['connectors']),
      ports: (d['ports'] as num?)?.toInt() ?? 0,
      kwPerPort: numbers(d['kwPerPort']),
      kwMax: (d['kwMax'] as num?)?.toDouble(),
      operator: (d['operator'] as String?)?.trim(),
      source: (d['source'] as String?) ?? 'ocm',
      otherNames: _strings(d['otherNames']),
      unverified: _flag(d['unverified']),
    );
  }
}

/// A station plus how far it is from the point we searched around.
class StationHit {
  const StationHit(this.station, this.km);

  final Station station;
  final double km;
}

final RegExp _plusCode = RegExp(
  r'\b[23456789CFGHJMPQRVWX]{2,8}\+[23456789CFGHJMPQRVWX]{0,3}\b,?\s*',
);

/// Removes plus codes such as "7M4Q+2X" from an address. (M8)
String stripPlusCode(String address) =>
    address.replaceAll(_plusCode, '').trim();
