import 'package:cloud_firestore/cloud_firestore.dart';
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

enum VehicleType { car, twoWheeler, threeWheeler }

extension VehicleTypeX on VehicleType {
  String get label => switch (this) {
    VehicleType.car => 'Car',
    VehicleType.twoWheeler => '2-wheeler',
    VehicleType.threeWheeler => '3-wheeler',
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

  static Vehicle? tryFromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final Map<String, dynamic>? m = d.data();
    if (m == null) return null;
    final List<String> plugs = [
      for (final Object? p in (m['plugs'] as List?) ?? const [])
        if (p is String && p.isNotEmpty) p,
    ];
    final String brand = (m['brand'] as String?)?.trim() ?? '';
    final String model = (m['model'] as String?)?.trim() ?? '';
    if (brand.isEmpty && model.isEmpty) return null;
    return Vehicle(
      id: d.id,
      type: VehicleTypeX.parse(m['type']),
      brand: brand,
      model: model,
      plugs: plugs,
      active: m['active'] == true,
      addedAt: (m['addedAt'] as Timestamp?)?.toDate(),
    );
  }
}

/// One model in the catalog.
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

  String get name => '$brand $model';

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

/// The catalog entry for a saved vehicle (null for one typed in by hand).
EvModel? findModel(String brand, String model) {
  final String b = brand.toLowerCase(), m = model.toLowerCase();
  for (final EvModel e in kEvCatalog) {
    if (e.brand.toLowerCase() == b && e.model.toLowerCase() == m) return e;
  }
  return null;
}

List<String> brandsOf(VehicleType t) {
  final List<String> out = [];
  for (final EvModel m in kEvCatalog) {
    if (m.type == t && !out.contains(m.brand)) out.add(m.brand);
  }
  return out;
}

List<EvModel> modelsOf(VehicleType t, String brand) => [
  for (final EvModel m in kEvCatalog)
    if (m.type == t && m.brand == brand) m,
];

/// "nexon" or "ather 450" -> matching models, best first.
List<EvModel> searchCatalog(String q) {
  final List<String> words = q
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return const [];
  return [
    for (final EvModel m in kEvCatalog)
      if (words.every(m.name.toLowerCase().contains)) m,
  ];
}
