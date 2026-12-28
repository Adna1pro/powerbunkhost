import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:powerbunkhost/models/body_type.dart';
import 'package:powerbunkhost/models/doc_date.dart';
import 'package:powerbunkhost/models/ev_catalog.dart';

export 'package:powerbunkhost/models/ev_catalog.dart';

/// Plug names, spelled exactly like Station.connectors so they can be
/// matched against the charger data.
const String kCcs2 = 'CCS2';
const String kType2 = 'Type 2';
const String kGbt = 'GB/T';
const String kChademo = 'CHAdeMO';
const String kThreePin = '3-pin';
const String kLeccs = 'LECCS';

/// Every plug a driver can pick by hand ("Change" on the add screen).
const List<String> kAllPlugs = [
  kCcs2,
  kType2,
  kGbt,
  kChademo,
  kThreePin,
  kLeccs,
];

/// DC plugs; the rest are AC.
const Set<String> kDcPlugs = {kCcs2, kGbt, kChademo, kLeccs};

String plugLabel(String p) => '$p · ${kDcPlugs.contains(p) ? 'DC' : 'AC'}';

enum VehicleType { car, twoWheeler, threeWheeler, commercial }

extension VehicleTypeX on VehicleType {
  String get label => switch (this) {
    VehicleType.car => 'Car',
    VehicleType.twoWheeler => '2-wheeler',
    VehicleType.threeWheeler => '3-wheeler',
    VehicleType.commercial => 'Van & truck',
  };

  /// The drawing used when a model has no body type of its own.
  BodyType get defaultBody => switch (this) {
    VehicleType.car => BodyType.hatchback,
    VehicleType.twoWheeler => BodyType.scooter,
    VehicleType.threeWheeler => BodyType.auto,
    VehicleType.commercial => BodyType.van,
  };

  static VehicleType parse(Object? v) => VehicleType.values.firstWhere(
    (t) => t.name == v,
    orElse: () => VehicleType.car,
  );
}

/// One EV the driver owns. Lives at users/{uid}/vehicles/{id}.
/// The one with active == true filters the map.
class Vehicle {
  const Vehicle({
    required this.id,
    required this.type,
    required this.brand,
    required this.model,
    required this.plugs,
    this.active = false,
    this.addedAt,
  });

  final String id;
  final VehicleType type;
  final String brand;
  final String model;
  final List<String> plugs;
  final bool active;
  final DateTime? addedAt;

  String get name => '$brand $model'.trim();

  /// Short name for the map chip: "Nexon EV".
  String get shortName => model.isNotEmpty ? model : brand;

  String get plugsLabel => plugs.join(', ');

  static Vehicle? tryFromDoc(DocumentSnapshot<Map<String, dynamic>> d) =>
      tryFromMap(d.id, d.data());

  static Vehicle? tryFromMap(String id, Map<String, dynamic>? m) {
    if (m == null) return null;
    final List<String> plugs = [
      for (final Object? p in (m['plugs'] as List?) ?? const [])
        if (p is String && p.isNotEmpty) p,
    ];
    final String brand = (m['brand'] as String?)?.trim() ?? '';
    final String model = (m['model'] as String?)?.trim() ?? '';
    if (brand.isEmpty && model.isEmpty) return null;
    return Vehicle(
      id: id,
      type: VehicleTypeX.parse(m['type']),
      brand: brand,
      model: model,
      plugs: plugs,
      active: m['active'] == true,
      addedAt: docDate(m['addedAt']),
    );
  }
}

/// One model in the catalog, with what drivers and the map need to know.
/// Specs are model-wide: [batteries] lists every pack sold, the rest are
/// the best figure across versions. Null = not published by our sources.
class EvModel {
  const EvModel(
    this.type,
    this.brand,
    this.model,
    this.plugs, {
    this.batteries = const [],
    this.rangeKm,
    this.topKmh,
    this.year,
    this.priceFrom,
    this.acKw,
    this.dcKw,
    this.discontinued = false,
    this.body,
    this.aliases = const [],
  });

  final VehicleType type;
  final String brand;
  final String model;
  final List<String> plugs;

  /// kWh of each battery option, smallest first.
  final List<double> batteries;

  /// Claimed range of the biggest pack, km.
  final int? rangeKm;
  final int? topKmh;

  /// Year the current version went on sale in India.
  final int? year;

  /// Lowest ex-showroom price, ₹.
  final int? priceFrom;

  /// Fastest AC (home / wall box) and DC (fast) charging, kW.
  final double? acKw;
  final double? dcKw;
  final bool discontinued;

  /// Its shape (null = the type's usual one; see [shape]).
  final BodyType? body;

  /// Other names people search by ("S1 Pro Plus" for "S1 Pro+").
  final List<String> aliases;

  BodyType get shape => body ?? type.defaultBody;

  String get name => '$brand $model';
  /// Stable Firestore document ID, e.g. "car-tata-nexon-ev".
  /// Type is included because a brand can sell the same model name
  /// in two categories.
  String get id => '${type.name}_$brand $model'
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9+]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');

  /// Plain map for Firestore. Null fields are left out to save space.
  Map<String, dynamic> toMap() => {
    'type': type.name,
    'brand': brand,
    'model': model,
    'plugs': plugs,
    if (batteries.isNotEmpty) 'batteries': batteries,
    if (rangeKm != null) 'rangeKm': rangeKm,
    if (topKmh != null) 'topKmh': topKmh,
    if (year != null) 'year': year,
    if (priceFrom != null) 'priceFrom': priceFrom,
    if (acKw != null) 'acKw': acKw,
    if (dcKw != null) 'dcKw': dcKw,
    if (discontinued) 'discontinued': true,
    if (body != null) 'body': body!.name,
    if (aliases.isNotEmpty) 'aliases': aliases,
  };

  /// Rebuilds a model from a Firestore map. Returns null if the
  /// document is missing the basics, so one bad document can't crash
  /// the whole list.
  static EvModel? tryFromMap(Map<String, dynamic>? m) {
    if (m == null) return null;
    final String brand = (m['brand'] as String?)?.trim() ?? '';
    final String model = (m['model'] as String?)?.trim() ?? '';
    if (brand.isEmpty || model.isEmpty) return null;

    List<String> strings(Object? v) => [
      for (final Object? e in (v as List?) ?? const [])
        if (e is String && e.isNotEmpty) e,
    ];

    final String? bodyName = m['body'] as String?;
    return EvModel(
      VehicleTypeX.parse(m['type']),
      brand,
      model,
      strings(m['plugs']),
      batteries: [
        for (final Object? e in (m['batteries'] as List?) ?? const [])
          if (e is num) e.toDouble(),
      ],
      rangeKm: (m['rangeKm'] as num?)?.toInt(),
      topKmh: (m['topKmh'] as num?)?.toInt(),
      year: (m['year'] as num?)?.toInt(),
      priceFrom: (m['priceFrom'] as num?)?.toInt(),
      acKw: (m['acKw'] as num?)?.toDouble(),
      dcKw: (m['dcKw'] as num?)?.toDouble(),
      discontinued: m['discontinued'] == true,
      body: bodyName == null
          ? null
          : BodyType.values.where((b) => b.name == bodyName).firstOrNull,
      aliases: strings(m['aliases']),
    );
  }


  static String _n(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

  /// "30 / 45 kWh"; '' when unknown.
  String get batteryLabel =>
      batteries.isEmpty ? '' : '${batteries.map(_n).join(' / ')} kWh';

  /// "45 kWh · 489 km · DC 60 kW", for lists.
  String get specLine => [
    if (batteries.isNotEmpty) batteryLabel,
    if (rangeKm != null) '$rangeKm km',
    if (dcKw != null) 'DC ${_n(dcKw!)} kW',
  ].join(' · ');
}

/// The EV list the app uses right now.
///
/// It starts as the copy built into the app ([kEvCatalog]), so the
/// pickers work offline and on the very first launch. EvCatalogSync
/// swaps in the online list from Firestore once it has it.
class EvCatalog {
  EvCatalog._();

  static List<EvModel> _models = kEvCatalog;

  /// Goes up by one each time the list is replaced, so a screen can
  /// listen and rebuild.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static List<EvModel> get models => _models;

  /// Uses [list] from now on. An empty list is ignored, so a broken
  /// download can never leave the pickers blank.
  static void replace(List<EvModel> list) {
    if (list.isEmpty) return;
    _models = List<EvModel>.unmodifiable(list);
    revision.value++;
  }

  /// Back to the built-in list (used by tests).
  @visibleForTesting
  static void reset() => _models = kEvCatalog;
}

/// The catalog entry for a saved vehicle (null for one typed in by hand).
EvModel? findModel(String brand, String model) {
  final String b = brand.toLowerCase(), m = model.toLowerCase();
  for (final EvModel e in EvCatalog.models) {
    if (e.brand.toLowerCase() == b && e.model.toLowerCase() == m) return e;
  }
  return null;
}

List<String> brandsOf(VehicleType t) {
  final List<String> out = [];
  for (final EvModel m in EvCatalog.models) {
    if (m.type == t && !out.contains(m.brand)) out.add(m.brand);
  }
  return out;
}

List<EvModel> modelsOf(VehicleType t, String brand) => [
  for (final EvModel m in EvCatalog.models)
    if (m.type == t && m.brand == brand) m,
];

/// "nexon", "ather 450" or "e rickshaw" → matching models, best first:
/// model names that start with what was typed, then current models.
List<EvModel> searchCatalog(String q) {
  String norm(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9+ ]'), ' ');
  final List<String> words = norm(
    q,
  ).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return const [];
  final List<(int, EvModel)> hits = [];
  for (final EvModel m in EvCatalog.models) {
    final String hay = norm(
      [m.name, m.type.label, m.shape.name, ...m.aliases].join(' '),
    );
    if (!words.every(hay.contains)) continue;
    final String model = norm(m.model);
    int score = 0;
    if (model.startsWith(words.last) || model.startsWith(words.first)) {
      score -= 2;
    }
    if (norm(m.brand).startsWith(words.first)) score -= 1;
    if (m.discontinued) score += 3;
    hits.add((score, m));
  }
  hits.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (int _, EvModel m) in hits) m];
}
