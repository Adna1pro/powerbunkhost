// lib/features/phase2/models/models.dart
import 'package:flutter/material.dart' show TimeOfDay;
import 'gun.dart';

enum HostType { individual, commercial }
enum Phase1Charger { socket, portable, wallbox, acfast, dc, unknown }
enum ChargerCat { socket6a, socket16a, portableAc, acWallbox, acFast, dcStandard, dcFast, dcSuper, dcUltra }
enum IdStatus { ok, pending, identified }
enum RegStatus { p1Review, p1Approved, draft, finalReview, corrections, verified }
enum AvMode { none, set, flex }
enum PhotoState { uploading, ok, failed }

T _en<T extends Enum>(List<T> v, Object? n, T fb) {
  for (final e in v) {
    if (e.name == n) return e;
  }
  return fb;
}

class Photo {
  /// A file on this phone, or a web address.
  final String path;
  final PhotoState state;

  /// The server's id, once the photo is stored there.
  final String? id;

  /// What the server still has in this place while a new photo for it is on
  /// its way, so a failed upload never loses the old photo.
  final String? old;

  const Photo({
    required this.path,
    this.state = PhotoState.uploading,
    this.id,
    this.old,
  });

  bool get onWeb => path.startsWith('http');

  /// How the server knows this photo. Null = it doesn't have it yet.
  String? get stored =>
      state == PhotoState.ok ? id ?? (onWeb ? path : old) : old;

  Map<String, dynamic> toJson() => {
    'path': path,
    'state': state.name,
    'id': ?id,
    'old': ?old,
  };

  factory Photo.fromJson(Map<String, dynamic> j) {
    final s = _en(PhotoState.values, j['state'], PhotoState.ok);
    return Photo(
      path: j['path'] as String,
      state: s == PhotoState.uploading ? PhotoState.failed : s,
      id: j['id'] as String?,
      old: j['old'] as String?,
    );
  }
}

class Availability {
  final AvMode mode;
  final Set<int> days; // 0=Mon..6=Sun
  final bool allDay;
  final TimeOfDay from, to;

  const Availability({
    this.mode = AvMode.none,
    this.days = const {},
    this.allDay = true,
    this.from = const TimeOfDay(hour: 6, minute: 0),
    this.to = const TimeOfDay(hour: 22, minute: 0),
  });

  bool get valid =>
      mode == AvMode.flex ||
          (mode == AvMode.set && days.isNotEmpty && (allDay || from != to));

  Availability copyWith({AvMode? mode, Set<int>? days, bool? allDay, TimeOfDay? from, TimeOfDay? to}) =>
      Availability(
        mode: mode ?? this.mode,
        days: days ?? this.days,
        allDay: allDay ?? this.allDay,
        from: from ?? this.from,
        to: to ?? this.to,
      );

  Map<String, dynamic> toJson() => {
    'mode': mode.name,
    'days': days.toList(),
    'allDay': allDay,
    'from': from.hour * 60 + from.minute,
    'to': to.hour * 60 + to.minute,
  };

  factory Availability.fromJson(Map<String, dynamic> j) {
    TimeOfDay t(Object? m, TimeOfDay d) =>
        m is int ? TimeOfDay(hour: m ~/ 60, minute: m % 60) : d;
    const d = Availability();
    return Availability(
      mode: _en(AvMode.values, j['mode'], AvMode.none),
      days: ((j['days'] as List?) ?? const []).map((e) => e as int).toSet(),
      allDay: (j['allDay'] as bool?) ?? true,
      from: t(j['from'], d.from),
      to: t(j['to'], d.to),
    );
  }
}

// NOTE: no @override annotations in this class: the field `override` shadows them.
class Charger {
  final String id;
  final Phase1Charger p1;
  final ChargerCat? cat;
  final List<String> conn;
  final String otherConnector;
  final List<Photo> photos;
  final int? price;
  final IdStatus idStatus;
  final bool seen;
  final Availability? override;
  final bool online;
  final String verification;
  final List<Gun> guns;
  final String serial;

  const Charger({
    required this.id,
    required this.p1,
    this.cat,
    this.conn = const [],
    this.otherConnector = '',
    this.photos = const [],
    this.price,
    this.idStatus = IdStatus.ok,
    this.seen = false,
    this.override,
    this.online = false,
    this.verification = 'none',
    this.guns = const [],
    this.serial = '',
  });

  Charger copyWith({
    ChargerCat? cat,
    bool clearCat = false,
    List<String>? conn,
    String? otherConnector,
    List<Photo>? photos,
    int? price,
    bool clearPrice = false,
    IdStatus? idStatus,
    bool? seen,
    Availability? override,
    bool clearOverride = false,
    bool? online,
    String? verification,
    List<Gun>? guns,
    String? serial,
  }) =>
      Charger(
        id: id,
        p1: p1,
        cat: clearCat ? null : (cat ?? this.cat),
        conn: conn ?? this.conn,
        otherConnector: otherConnector ?? this.otherConnector,
        photos: photos ?? this.photos,
        price: clearPrice ? null : (price ?? this.price),
        idStatus: idStatus ?? this.idStatus,
        seen: seen ?? this.seen,
        override: clearOverride ? null : (override ?? this.override),
        online: online ?? this.online,
        verification: verification ?? this.verification,
        guns: guns ?? this.guns,
        serial: serial ?? this.serial,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'p1': p1.name,
    'cat': cat?.name,
    'conn': conn,
    'otherConnector': otherConnector,
    'photos': photos.map((p) => p.toJson()).toList(),
    'price': price,
    'idStatus': idStatus.name,
    'seen': seen,
    'override': override?.toJson(),
    'online': online,
    'verification': verification,
    'guns': guns.map((g) => g.toJson()).toList(),
    'serial': serial,
  };

  factory Charger.fromJson(Map<String, dynamic> j) {
    final Phase1Charger p1 =
    _en(Phase1Charger.values, j['p1'], Phase1Charger.unknown);
    final ChargerCat? cat = j['cat'] == null
        ? null
        : _en(ChargerCat.values, j['cat'], ChargerCat.acWallbox);
    final List<String> conn =
    ((j['conn'] as List?) ?? const []).map((e) => e as String).toList();
    final Object? rawGuns = j['guns'];
    // Chargers saved before guns existed get a starting list.
    final List<Gun> guns = rawGuns is List
        ? rawGuns
        .map((e) => Gun.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList()
        : cat == null
        ? <Gun>[]
        : (cat == ChargerCat.socket6a || cat == ChargerCat.socket16a)
        ? [const Gun(id: 'A', connector: 'socket')]
        : gunsFromConnectors(conn);
    return Charger(
      id: j['id'] as String,
      p1: p1,
      cat: cat,
      conn: conn,
      otherConnector: (j['otherConnector'] as String?) ?? '',
      photos: ((j['photos'] as List?) ?? const [])
          .map((e) => Photo.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      price: j['price'] as int?,
      idStatus: _en(IdStatus.values, j['idStatus'], IdStatus.ok),
      seen: (j['seen'] as bool?) ?? false,
      override: j['override'] == null
          ? null
          : Availability.fromJson(
          Map<String, dynamic>.from(j['override'] as Map)),
      online: (j['online'] as bool?) ?? false,
      verification: (j['verification'] as String?) ?? 'none',
      guns: guns,
      serial: (j['serial'] as String?) ?? '',
    );
  }
}

class Registration {
  final String name;
  final Set<String> vehicles;
  final List<Photo> parking;
  final Availability common;
  final Set<String> amenities;
  final List<Charger> chargers;
  final RegStatus status;
  final String? correction;
  final String? note;

  const Registration({
    this.name = '',
    this.vehicles = const {},
    this.parking = const [],
    this.common = const Availability(),
    this.amenities = const {},
    this.chargers = const [],
    this.status = RegStatus.p1Review,
    this.correction,
    this.note,
  });

  Registration copyWith({
    String? name,
    Set<String>? vehicles,
    List<Photo>? parking,
    Availability? common,
    Set<String>? amenities,
    List<Charger>? chargers,
    RegStatus? status,
    String? correction,
    bool clearCorrection = false,
    String? note,
  }) =>
      Registration(
        name: name ?? this.name,
        vehicles: vehicles ?? this.vehicles,
        parking: parking ?? this.parking,
        common: common ?? this.common,
        amenities: amenities ?? this.amenities,
        chargers: chargers ?? this.chargers,
        status: status ?? this.status,
        correction: clearCorrection ? null : (correction ?? this.correction),
        note: note ?? this.note,
      );

  Map<String, dynamic> toJson() => {
    'name': name,
    'vehicles': vehicles.toList(),
    'parking': parking.map((p) => p.toJson()).toList(),
    'common': common.toJson(),
    'amenities': amenities.toList(),
    'chargers': chargers.map((c) => c.toJson()).toList(),
    'status': status.name,
    'correction': correction,
    'note': note,
  };

  factory Registration.fromJson(Map<String, dynamic> j) => Registration(
    name: (j['name'] as String?) ?? '',
    vehicles: ((j['vehicles'] as List?) ?? const []).map((e) => e as String).toSet(),
    parking: ((j['parking'] as List?) ?? const [])
        .map((e) => Photo.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    common: j['common'] == null
        ? const Availability()
        : Availability.fromJson(Map<String, dynamic>.from(j['common'] as Map)),
    amenities: ((j['amenities'] as List?) ?? const []).map((e) => e as String).toSet(),
    chargers: ((j['chargers'] as List?) ?? const [])
        .map((e) => Charger.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    status: _en(RegStatus.values, j['status'], RegStatus.p1Review),
    correction: j['correction'] as String?,
    note: j['note'] as String?,
  );
}

class Phase1Data {
  final HostType hostType;
  final String phone;
  final String address;
  final double lat, lng;
  final List<Phase1Charger> chargers;
  final List<List<String>> knownConnectors;

  const Phase1Data({
    required this.hostType,
    required this.phone,
    required this.address,
    required this.lat,
    required this.lng,
    required this.chargers,
    required this.knownConnectors,
  });

  Phase1Data copyWith({
    HostType? hostType,
    List<Phase1Charger>? chargers,
    List<List<String>>? knownConnectors,
  }) =>
      Phase1Data(
        hostType: hostType ?? this.hostType,
        phone: phone,
        address: address,
        lat: lat,
        lng: lng,
        chargers: chargers ?? this.chargers,
        knownConnectors: knownConnectors ?? this.knownConnectors,
      );

  static const fallback = Phase1Data(
    hostType: HostType.individual,
    phone: '+91 90000 00000',
    address: 'Anna Nagar, Chennai',
    lat: 13.0850,
    lng: 80.2101,
    chargers: [Phase1Charger.wallbox],
    knownConnectors: [[]],
  );
}

/// Vehicle type id → the label the host picked it by. Shared by the first
/// step and Review, so both say the same words. (H14)
const Map<String, String> kVehicleTypeLabels = {
  '2w': 'Bikes and scooters',
  '3w': 'Autos',
  '4w': 'Cars',
  'van': 'Vans',
  'truck': 'Trucks',
  'bus': 'Buses',
};

/// Amenity id → its label. An id that isn't here was typed by the host.
const Map<String, String> kAmenityLabels = {
  'washroom': 'Toilet',
  'snacks': 'Food and drinks',
  'waiting': 'Place to sit',
  'wifi': 'Wi-Fi',
  'water': 'Drinking water',
  'cctv': 'CCTV',
  'covered': 'Covered parking',
  'restaurant': 'Restaurant',
  'wheelchair': 'Wheelchair access',
  'outdoor': 'Outdoor seating',
};
