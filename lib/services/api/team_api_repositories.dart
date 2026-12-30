import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:powerbunkhost/models/app_notification.dart';
import 'package:powerbunkhost/models/app_user.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/models/charge_session.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/models/charger_change.dart';
import 'package:powerbunkhost/models/saved_charger.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/p2/features/phase2/data/firestore_registration_repository.dart';
import 'package:powerbunkhost/p2/features/phase2/data/photo_store.dart';
import 'package:powerbunkhost/p2/features/phase2/data/repositories.dart';
import 'package:powerbunkhost/p2/features/phase2/models/models.dart'
    show Photo, RegStatus, Registration;
import 'package:powerbunkhost/services/api/api_client.dart';
import 'package:powerbunkhost/services/api/team_api_client.dart';
import 'package:powerbunkhost/services/charger_repository.dart';
import 'package:powerbunkhost/services/engagement_repository.dart';
import 'package:powerbunkhost/services/public_charger_repository.dart';
import 'package:powerbunkhost/services/report_repository.dart';
import 'package:powerbunkhost/services/request_repository.dart';
import 'package:powerbunkhost/services/saved_repository.dart';
import 'package:powerbunkhost/services/session_repository.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/services/vehicle_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The app's repositories on the team's API (Express + MySQL). main.dart
// picks these when POWERBUNK_API_BASE is set; the screens don't change.
//
// Calls marked NOT YET are ones we asked the team to add. Until they exist
// the server answers 404 and the screen shows its normal error.

const Duration _slow = Duration(minutes: 1); // lists only this person changes

String _enc(String s) => Uri.encodeComponent(s);

const Set<String> _numbers = {
  'lat', 'lng', 'price', 'amount', 'etaMin', 'kwh', 'cost', 'ports', //
};
const Set<String> _ids = {'id', 'chargerId', 'propertyId', 'stationId'};

/// Ids are always text and amounts always numbers, however they were sent
/// (MySQL drivers give big ids and decimals as text).
JsonMap _clean(JsonMap m) => {
  for (final e in m.entries)
    e.key: e.value == null
        ? null
        : _ids.contains(e.key)
        ? '${e.value}'
        : _numbers.contains(e.key) && e.value is String
        ? num.tryParse(e.value as String)
        : e.value,
};

/// An empty list where the person has no account there yet (guests), or
/// where the call does not exist yet. Being offline is still an error.
Future<List<JsonMap>> _orNone(Future<List<JsonMap>> list) async {
  try {
    return await list;
  } on ApiException catch (e) {
    if (e.status == 403 || e.status == 404 || e.status == 409) return const [];
    rethrow;
  }
}

class TeamUserRepository implements UserRepository {
  TeamUserRepository([TeamApiClient? api])
    : _api = api ?? TeamApiClient.instance;
  final TeamApiClient _api;

  static AppUser _user(JsonMap m) =>
      AppUser.fromMap('${m['firebaseUid'] ?? m['uid']}', m);

  /// The server reads phone, name and email from the sign-in token itself.
  Future<AppUser?> _sync() async {
    await _api.renewToken();
    final m = (await _api.post('/auth/sync', <String, Object>{}))! as JsonMap;
    final Object? u = m['user'];
    return u is JsonMap ? _user(u) : null; // null = a guest
  }

  @override
  Future<AppUser> ensureUser(User fbUser, {String? phone}) =>
      syncFromAuth(fbUser);

  @override
  Future<AppUser> syncFromAuth(User u) async =>
      await _sync() ?? AppUser(uid: u.uid, phone: '');

  @override
  Future<void> setPhone(
    String uid,
    String phoneE164, {
    bool verified = false,
    bool acceptedTerms = false,
  }) async {
    final AppUser? u = await _sync();
    if (u?.phone != phoneE164) {
      throw const ApiException(
        403,
        'PHONE_VERIFICATION_REQUIRED',
        'The number must be checked by SMS first.',
      );
    }
    if (!acceptedTerms) return;
    try {
      await _api.post('/me/terms', <String, Object>{}); // NOT YET
    } on ApiException catch (e) {
      // Test builds may go on without it. A store build must not: the
      // person's agreement has to be on record.
      if (e.status != 404 || kReleaseMode) rethrow;
      debugPrint('[team] terms not recorded: $e');
    }
  }

  @override
  Stream<Set<String>> watchBlocked(String uid) => _api
      .watch('/me/blocked', load: () => _orNone(_api.list('/me/blocked')))
      .map((v) => {for (final Object? m in v! as List) '${(m! as Map)['id']}'});

  @override
  Future<void> block(String uid, String otherUid) =>
      _api.put('/me/blocked/${_enc(otherUid)}', <String, Object>{}); // NOT YET

  @override
  Future<void> unblock(String uid, String otherUid) =>
      _api.delete('/me/blocked/${_enc(otherUid)}'); // NOT YET

  /// Null = no account there yet (a guest).
  Future<JsonMap?> _profile() async {
    try {
      return (await _api.map('/me/profile'))['user'] as JsonMap?;
    } on ApiException catch (e) {
      const none = {
        'REGISTRATION_REQUIRED',
        'PROFILE_SYNC_REQUIRED',
        'RECORD_NOT_FOUND',
      };
      if (none.contains(e.code)) return null;
      rethrow;
    }
  }

  @override
  Stream<AppUser?> watchUser(String uid) => _api
      .watch('/me/profile', load: _profile)
      .map((v) => v == null ? null : _user(v as JsonMap));

  @override
  Future<AppUser?> getUser(String uid) async {
    final JsonMap? m = await _profile();
    return m == null ? null : _user(m);
  }

  @override
  Stream<List<AppNotification>> watchNotifications(String uid) => _api
      .watch('/me/notifications', load: () => _api.pages('/me/notifications'))
      .map(
        (v) => [
          for (final Object? m in v! as List)
            if (_clean(m! as JsonMap) case final JsonMap n)
              AppNotification.fromMap(n['id'] as String, n),
        ],
      );

  @override
  Future<void> deleteNotification(String uid, String id) =>
      _api.delete('/me/notifications/${_enc(id)}');

  @override
  Future<void> updateProfile(
    String uid, {
    required String name,
    required String email,
    String? photoUrl,
    bool setPhoto = false,
  }) => _api.patch('/me/profile', {
    'name': name,
    'email': email,
    if (setPhoto) 'photoUrl': photoUrl,
  });

  @override
  Future<void> setAccepting(String uid, bool on) =>
      _api.post('/me/host/availability', {'accepting': on});

  @override
  Future<void> deleteUserData(String uid) => _api.delete('/me'); // NOT YET
}

/// Unsent answers, kept on this phone per account and charger.
class _PhoneNotes {
  _PhoneNotes(this._kind);
  final String _kind;

  String _key(String? uid, String id) => 'team_${_kind}_${uid}_$id';

  Future<JsonMap?> read(String? uid, String id) async {
    final p = await SharedPreferences.getInstance();
    final String? s = p.getString(_key(uid, id));
    return s == null ? null : jsonDecode(s) as JsonMap;
  }

  Future<void> write(String? uid, String id, JsonMap? value) async {
    final p = await SharedPreferences.getInstance();
    await (value == null
        ? p.remove(_key(uid, id))
        : p.setString(_key(uid, id), jsonEncode(value)));
  }
}

class TeamChargerRepository implements ChargerRepository {
  TeamChargerRepository([TeamApiClient? api])
    : _api = api ?? TeamApiClient.instance;
  final TeamApiClient _api;

  /// Details typed before the first review is passed (the server takes them
  /// only after it), and changes to a sent charger that are not sent yet
  /// (the server would take the charger off the map at the first save).
  final _PhoneNotes _early = _PhoneNotes('details');
  final _PhoneNotes _changes = _PhoneNotes('change');

  static String _at(String id) => '/me/chargers/${_enc(id)}';

  static String _p1(ChargerKind k) => switch (k) {
    ChargerKind.homeSocket => 'socket',
    ChargerKind.acCharger => 'wallbox',
    ChargerKind.portable => 'portable',
    ChargerKind.dcFast => 'dc',
    ChargerKind.evCharger => 'unknown',
  };

  static ChargerKind _kind(Object? p1) => switch (p1) {
    'socket' => ChargerKind.homeSocket,
    'wallbox' || 'acfast' => ChargerKind.acCharger,
    'portable' => ChargerKind.portable,
    'dc' => ChargerKind.dcFast,
    _ => ChargerKind.evCharger,
  };

  static bool _inPhase1(JsonMap m) => '${m['stage']}'.startsWith('p1');

  /// Their stage as the app's (status, detailsVersion, status of the answers).
  static (String, int, String) _stage(Object? s) => switch (s) {
    'p1Approved' => (Charger.approved, 0, 'p1Approved'),
    'p1Rejected' => (Charger.rejected, 0, 'p1Review'),
    'draft' => (Charger.approved, 0, 'draft'),
    'finalReview' => (Charger.underReview, 2, 'finalReview'),
    'corrections' => (Charger.needsChanges, 2, 'corrections'),
    'verified' => (Charger.approved, 2, 'verified'),
    'suspended' => (Charger.suspended, 2, 'finalReview'),
    // p1Review, or a stage this version doesn't know: "In review".
    _ => ('in_first_review', 0, 'p1Review'),
  };

  /// Their charger as the map [Charger.fromMap] and Phase 2 read.
  Future<JsonMap> _toApp(JsonMap raw, {JsonMap? property}) async {
    final JsonMap m = _clean(raw);
    final String id = m['id'] as String;
    final (String status, int version, String answers) = _stage(m['stage']);
    List<JsonMap> photos(Object? v) => [
      for (final Object? p in (v as List?) ?? const [])
        {'path': '${p is Map ? p['url'] : p}', 'state': 'ok'},
    ];
    final JsonMap? details = _inPhase1(m)
        ? await _early.read(_api.uid, id)
        : {
            'name': property?['name'] ?? '',
            'vehicles': property?['vehicles'] ?? const [],
            'amenities': property?['amenities'] ?? const [],
            'parking': photos(m['parking']),
            'common': m['availability'] ?? m['schedule'],
            'status': answers,
            'correction': m['rejectionReason'],
            'chargers': [
              {
                'id': 'c1',
                'p1': m['p1'],
                'cat': m['cat'],
                'conn': m['conn'] ?? const [],
                'otherConnector': m['otherConnector'] ?? '',
                'photos': photos(m['photos']),
                'price': (m['price'] as num?)?.toInt(),
                'override': m['override'],
                'guns': m['guns'],
                'serial': m['serial'] ?? '',
                'online': m['online'] == true,
              },
            ],
          };
    return {
      'id': id,
      'kind': _kind(m['p1']).name,
      'property': m['propertyType'],
      for (final String k in const [
        'lat',
        'lng',
        'addressTitle',
        'addressSubtitle',
        'locality',
        'createdAt',
        'rejectionReason',
      ])
        k: m[k],
      'customName': m['name'],
      'status': status,
      'detailsVersion': version,
      'live': m['online'] == true,
      'details': details,
      'draft': await _changes.read(_api.uid, id),
    };
  }

  /// One charger with its property, where name and vehicles are kept.
  Future<JsonMap> _load(String id) async {
    final JsonMap m = await _api.record(_at(id));
    return _toApp(m, property: await _property(m));
  }

  Future<JsonMap?> _property(JsonMap charger) async => (await _api.list(
    '/me/properties',
  )).where((p) => '${p['id']}' == '${charger['propertyId']}').firstOrNull;

  Future<List<Object?>> _list() async => [
    for (final m in await _orNone(_api.pages('/me/chargers'))) await _toApp(m),
  ];

  static Charger _charger(Object? m) =>
      Charger.fromMap((m! as JsonMap)['id'] as String, m as JsonMap);

  @override
  Stream<List<Charger>> watchChargers(String uid) => _api
      .watch('/me/chargers', load: _list)
      .map((v) => (v! as List).map(_charger).toList());

  /// Property and name of a charger that is being added, kept until the
  /// server said yes, so a second try sends exactly the same.
  final Map<String, ({String propertyId, String name})> _adding = {};

  @override
  Future<Charger> addCharger(
    String uid, {
    required ChargerKind kind,
    required String property,
    required double lat,
    required double lng,
    required String addressTitle,
    required String addressSubtitle,
    required String locality,
  }) async {
    final String key = '$uid|$kind|$property|$lat|$lng|$addressTitle';
    final ({String propertyId, String name}) a = _adding[key] ??=
        await _prepare(
          ChargerBasics(
            kind: kind,
            property: property,
            lat: lat,
            lng: lng,
            addressTitle: addressTitle,
            addressSubtitle: addressSubtitle,
            locality: locality,
          ),
        );
    final JsonMap m = await _api.create('/me/chargers', {
      'propertyId': a.propertyId,
      'p1': _p1(kind),
      'name': a.name,
    });
    _adding.remove(key);
    return _charger(await _toApp(m));
  }

  Future<({String propertyId, String name})> _prepare(ChargerBasics b) async {
    if ((await _api.map('/me/host'))['host'] == null) {
      await _api.post('/me/host', {'hostType': b.property});
    }
    final JsonMap place = await _api.create('/me/properties', {
      'propertyType': b.property,
      'name': b.addressTitle,
      'addressTitle': b.addressTitle,
      'addressSubtitle': b.addressSubtitle,
      'locality': b.locality,
      'lat': b.lat,
      'lng': b.lng,
      'vehicles': const <String>[],
      'amenities': const <String>[],
    });
    // Drivers see this name, so it is the full automatic one.
    final int before = (await _list())
        .map(_charger)
        .where(
          (c) =>
              c.kind == b.kind &&
              c.locality.toLowerCase() == b.locality.toLowerCase(),
        )
        .length;
    final JsonMap me = (await _api.map('/me/profile'))['user'] as JsonMap;
    final String name = Charger.fromMap('', {
      ...b.toMap(),
      'seq': before + 1,
    }).displayName(TeamUserRepository._user(me).firstName);
    return (propertyId: '${place['id']}', name: name);
  }

  @override
  Future<void> setCustomName(String uid, String chargerId, String name) =>
      _api.patch('${_at(chargerId)}/name', {'name': name.trim()}); // NOT YET

  @override
  RegistrationRepository registrationFor(String uid, String id) =>
      _TeamRegistrationRepository(this, id);

  @override
  PhotoStore photosFor(String id) => TeamPhotoStore(_api, _at(id));

  /// Saves the answers, or sends them to the final review.
  Future<void> _send(String id, Registration r, {required bool submit}) async {
    final JsonMap m = await _api.record(_at(id));
    final JsonMap? place = await _property(m);
    final JsonMap j = r.toJson();
    final Set<String> had = {
      for (final Object? v in (place?['vehicles'] as List?) ?? const []) '$v',
    };
    final Set<String> hadAmenities = {
      for (final Object? v in (place?['amenities'] as List?) ?? const []) '$v',
    };
    final JsonMap patch = {
      if (r.name.trim().isNotEmpty && r.name.trim() != place?['name'])
        'name': r.name.trim(),
      if (!setEquals(had, r.vehicles)) 'vehicles': j['vehicles'],
      if (!setEquals(hadAmenities, r.amenities)) 'amenities': j['amenities'],
    };
    final JsonMap c = (j['chargers'] as List).first as JsonMap;
    // A photo that is still only on this phone means nothing to the server.
    List<String> stored(List<Photo> l) => [for (final p in l) ?p.stored];
    try {
      if (patch.isNotEmpty) {
        await _api.patch('/me/properties/${m['propertyId']}', patch);
      }
      await _api.change(
        submit ? 'POST' : 'PUT',
        _at(id),
        submit ? 'submit' : 'details',
        {
          for (final String k in const [
            'cat',
            'conn',
            'otherConnector',
            'price',
            'override',
            'guns',
            'serial',
          ])
            k: c[k],
          'photos': stored(r.chargers.first.photos),
          'parking': stored(r.parking),
          'availability': j['common'],
          'powerKw': null,
        },
        current: m,
      );
    } on ApiException catch (e) {
      if (e.status != 409 || !_inPhase1(m)) rethrow;
      // Still in the first review: nothing typed gets lost, but it isn't
      // sent either.
      await _early.write(_api.uid, id, j);
      if (submit) rethrow;
      return;
    }
    await _early.write(_api.uid, id, null);
  }

  /// The part of a photo's link that stays the same.
  static String _file(String url) => url.split('?').first;

  static bool _samePlaceAndKind(Charger c, ChargerBasics b) =>
      c.kind == b.kind &&
      c.property == b.property &&
      (c.lat - b.lat).abs() < 1e-6 &&
      (c.lng - b.lng).abs() < 1e-6;

  /// Another type, property or location for the same charger.
  Future<void> _move(String id, ChargerBasics b) =>
      _api.change('PATCH', _at(id), 'basics', {
        ...b.toMap()
          ..remove('kind')
          ..remove('property'),
        'p1': _p1(b.kind),
        'propertyType': b.property,
      }); // NOT YET

  @override
  Future<Charger> startChange(String uid, String id, ChargerBasics next) async {
    final JsonMap m = await _load(id);
    final Charger current = _charger(m);
    final JsonMap? details = detailsForChange(
      next: next,
      currentKind: current.kind,
      currentProperty: current.property,
      details: m['details'],
      draft: m['draft'],
    );
    if (current.isSubmitted) {
      await _changes.write(_api.uid, id, {
        ...next.toMap(),
        'details': ?details,
      });
    } else if (!_samePlaceAndKind(current, next)) {
      await _move(id, next);
      if (details == null) await _early.write(_api.uid, id, null);
    }
    return current.withBasics(next);
  }

  @override
  Future<JsonMap?> loadChangeDetails(String uid, String id) async {
    final Object? d = (await _changes.read(_api.uid, id))?['details'];
    if (d is! JsonMap || d.isEmpty) return null;
    // The photo links in it stop working after a few minutes: use new ones.
    final JsonMap now = await _api.record(_at(id));
    final Map<String, String> fresh = {
      for (final Object? u in [...?now['photos'], ...?now['parking']])
        _file('$u'): '$u',
    };
    void renew(Object? photos) {
      for (final Object? p in (photos as List?) ?? const []) {
        if (p is Map) p['path'] = fresh[_file('${p['path']}')] ?? p['path'];
      }
    }

    renew(d['parking']);
    for (final Object? c in (d['chargers'] as List?) ?? const []) {
      if (c is Map) renew(c['photos']);
    }
    return d;
  }

  @override
  Future<void> saveChangeDetails(String uid, String id, JsonMap details) async {
    final JsonMap? draft = await _changes.read(_api.uid, id);
    if (draft == null) throw StateError('There is no change to save.');
    await _changes.write(_api.uid, id, {...draft, 'details': details});
  }

  @override
  Future<void> submitChange(String uid, String id, JsonMap details) async {
    final ChargerBasics? next = ChargerBasics.fromMap(
      await _changes.read(_api.uid, id),
    );
    if (next == null) throw StateError('There is no change to send.');
    if (!_samePlaceAndKind(_charger(await _load(id)), next)) {
      await _move(id, next);
    }
    await _send(id, Registration.fromJson(details), submit: true);
    await _changes.write(_api.uid, id, null);
  }

  @override
  Future<void> discardChange(String uid, String id) =>
      _changes.write(_api.uid, id, null);

  /// The server tells the host itself.
  @override
  Future<void> announceStage(String uid, Charger c) async {}

  @override
  Future<JsonMap> loadDetails(String uid, String id) async =>
      (await _load(id))['details'] as JsonMap? ?? {};

  @override
  Future<void> setLive(String uid, String id, bool live) =>
      _api.change('POST', _at(id), 'online', {'online': live});

  @override
  Future<void> setPrice(String uid, String id, int price) =>
      _api.change('PATCH', _at(id), 'operating-settings', {'price': price});

  @override
  Future<void> setGunInService(String uid, String id, String gun, bool on) =>
      _api.change('PATCH', _at(id), 'operating-settings', {
        'gunService': [
          {'id': gun, 'inService': on},
        ],
      });

  @override
  Future<void> deleteCharger(String uid, String chargerId) async {
    await _api.delete(_at(chargerId)); // NOT YET
    await _early.write(_api.uid, chargerId, null);
    await _changes.write(_api.uid, chargerId, null);
  }

  /// Part of "Delete account": DELETE /me removes them together with the
  /// rest, so a failure can't leave half an account behind.
  @override
  Future<void> deleteAllChargers(String uid) async {}
}

/// Phase 2 answers of a new charger.
/// Sends a host's photo straight to the storage, then lets the server check it.
class TeamPhotoStore implements PhotoStore {
  TeamPhotoStore(this._api, this._charger);

  final TeamApiClient _api;
  final String _charger;

  /// What the file really is, from its first bytes; names can be wrong.
  static String? typeOf(Uint8List b) {
    bool at(int i, List<int> want) =>
        b.length >= i + want.length &&
        listEquals(b.sublist(i, i + want.length), want);
    if (at(0, const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
    if (at(0, const [0x89, 0x50, 0x4E, 0x47])) return 'image/png';
    if (at(0, 'RIFF'.codeUnits) && at(8, 'WEBP'.codeUnits)) return 'image/webp';
    return null;
  }

  @override
  Future<StoredPhoto> upload(String path, PhotoKind kind) async {
    final Uint8List bytes;
    try {
      bytes = await File(path).readAsBytes();
    } on FileSystemException {
      throw const PhotoRefused('This photo is gone. Choose it again.');
    }
    final String? type = typeOf(bytes);
    if (type == null) {
      throw const PhotoRefused("This photo type isn't supported. Try another.");
    }
    try {
      final JsonMap go =
          ((await _api.post('$_charger/photos/uploads', {
                    'category': kind.name.toUpperCase(),
                    'contentType': type,
                    'bytes': bytes.length,
                  }))!
                  as JsonMap)['record']
              as JsonMap;
      await _api.sendFile(
        '${go['url']}',
        Map<String, String>.from(go['headers'] as Map),
        bytes,
      );
      final JsonMap p = await _complete('${go['uploadId']}');
      return StoredPhoto('${p['id']}', '${p['url']}');
    } on ApiException catch (e) {
      // These say what is wrong with the photo, or to wait.
      if (e.code != 'UPLOAD_FAILED' &&
          const {413, 422, 429}.contains(e.status)) {
        throw PhotoRefused(e.message);
      }
      rethrow;
    }
  }

  /// Asking twice is safe: the server gives the same photo back.
  Future<JsonMap> _complete(String id) async {
    final String path = '$_charger/photos/uploads/${_enc(id)}/complete';
    Object? out;
    try {
      out = await _api.post(path, const <String, Object?>{});
    } catch (e) {
      if (e is ApiException && e.status < 500) rethrow;
      out = await _api.post(path, const <String, Object?>{});
    }
    return (out! as JsonMap)['record'] as JsonMap;
  }
}

class _TeamRegistrationRepository implements RegistrationRepository {
  _TeamRegistrationRepository(this._chargers, this._id);
  final TeamChargerRepository _chargers;
  final String _id;

  @override
  Future<Registration?> load() async =>
      FirestoreRegistrationRepository.fromCharger(await _chargers._load(_id));

  @override
  Future<void> save(Registration r) =>
      _chargers._send(_id, r, submit: r.status == RegStatus.finalReview);
}

/// Host chargers on the map. The server writes this list itself and gives it
/// by area: up to 200 km around a point.
class TeamPublicChargerRepository extends PublicChargerRepository {
  TeamPublicChargerRepository([TeamApiClient? api])
    : _api = api ?? TeamApiClient.instance;
  final TeamApiClient _api;

  static const double _radiusKm = 200;
  static const double _moveKm = 50; // ask again after moving this far

  final ValueNotifier<(double, double)?> _center = ValueNotifier(null);

  @override
  void near(double lat, double lng) {
    final (double, double)? c = _center.value;
    if (c != null &&
        Geolocator.distanceBetween(c.$1, c.$2, lat, lng) < _moveKm * 1000) {
      return;
    }
    _center.value = (lat, lng);
  }

  @override
  Stream<List<Station>> watch() {
    StreamSubscription<Object?>? sub;
    late final StreamController<List<Station>> out;
    void ask() {
      final (double, double)? c = _center.value;
      if (c == null) return; // the map has not said where it is yet
      sub?.cancel();
      final String path =
          '/stations/nearby?source=powerbunk'
          '&lat=${c.$1}&lng=${c.$2}&radiusKm=${_radiusKm.round()}';
      sub = _api
          .watch(
            path,
            every: const Duration(seconds: 20),
            load: () => _load(path),
          )
          .listen(
            (v) => out.add([
              for (final Object? m in v! as List)
                ?PublicChargerRepository.toStation(
                  (m! as JsonMap)['chargerId'] as String,
                  m as JsonMap,
                ),
            ]),
          );
    }

    out = StreamController<List<Station>>(
      onListen: () {
        _center.addListener(ask);
        ask();
      },
      onCancel: () {
        _center.removeListener(ask);
        return sub?.cancel();
      },
    );
    return out.stream;
  }

  /// The public list doesn't say whose charger it is. The screens hide a
  /// person's own chargers and those of blocked hosts by "hostUid", so that
  /// is filled in here for exactly those.
  Future<List<JsonMap>> _load(String path) async {
    final (
      List<JsonMap> all,
      List<JsonMap> mine,
      List<JsonMap> blocked,
    ) = await (
      _api.pages(path),
      _orNone(_api.pages('/me/chargers')),
      _orNone(_api.list('/me/blocked')), // NOT YET
    ).wait;
    final Map<String, String?> owner = {
      for (final m in blocked)
        for (final Object? id in (m['chargerIds'] as List?) ?? const [])
          '$id': '${m['id']}',
      for (final m in mine) '${m['id']}': _api.uid,
    };
    return [
      for (final JsonMap s in all.map(_clean))
        {
          ...s,
          'plugs': s['connectors'],
          'guns': s['ports'],
          'hostUid': owner[s['chargerId']],
        },
    ];
  }

  @override
  Future<void> sync({
    required String uid,
    required List<Charger> chargers,
    required String firstName,
    required bool accepting,
    required Set<String> busyIds,
  }) async {}

  @override
  Future<void> remove(String chargerId) async {}
}

class TeamEngagementRepository implements EngagementRepository {
  TeamEngagementRepository([TeamApiClient? api])
    : _api = api ?? TeamApiClient.instance;
  final TeamApiClient _api;
  final Set<String> _done = {}; // already sent in this session

  @override
  Future<void> log(Station s, String kind) async {
    final String? uid = _api.uid;
    if (!s.isPowerbunk || uid == null || s.hostUid == uid) return;
    final String day = EngagementRepository.dayOf(DateTime.now());
    if (!_done.add('$uid/${s.chargerId}/$day/$kind')) return;
    try {
      await _api.post('/me/charger-engagement', {
        'chargerId': s.chargerId,
        'kind': kind,
      });
    } catch (e) {
      debugPrint('[engagement] $kind: $e');
    }
  }

  /// Totals over all of the host's chargers; the server has no per-charger
  /// numbers.
  @override
  Future<Map<String, int>> totals(List<String> chargerIds) async {
    final Map<String, int> out = {
      for (final String k in EngagementRepository.kinds) k: 0,
    };
    if (chargerIds.isEmpty) return out;
    try {
      final JsonMap m = await _api.map('/me/charger-engagement/summary');
      final JsonMap r = m['counts'] as JsonMap;
      return {for (final k in out.keys) k: (r[k] as num?)?.toInt() ?? 0};
    } catch (e) {
      debugPrint('[engagement] totals: $e');
      return out;
    }
  }
}

class TeamRequestRepository implements RequestRepository {
  TeamRequestRepository([TeamApiClient? api])
    : _api = api ?? TeamApiClient.instance;
  final TeamApiClient _api;

  static String _at(String id) => '/me/charging-requests/${_enc(id)}';

  static ChargeRequest? _request(Object? m) {
    final JsonMap r = _clean(m! as JsonMap);
    return ChargeRequest.tryFromMap(r['id'] as String, r);
  }

  Stream<List<ChargeRequest>> _watch(String role) {
    final String path = '/me/charging-requests?role=$role';
    return _api
        .watch(path, load: () => _orNone(_api.pages(path)))
        .map((v) => [for (final Object? m in v! as List) ?_request(m)]);
  }

  @override
  Stream<List<ChargeRequest>> watchMine() =>
      _api.uid == null ? const Stream.empty() : _watch('driver');

  @override
  Stream<List<ChargeRequest>> watchHosting(String uid) => _watch('host');

  @override
  Stream<ChargeRequest?> watchOne(String id) => _api
      .watch(
        _at(id),
        every: const Duration(seconds: 5),
        load: () => _api.record(_at(id)),
      )
      .map(_request);

  /// Name and phone come from the account and plugs from the vehicle; the
  /// server looks them up itself.
  @override
  Future<String> send({
    required Station charger,
    required String driverName,
    required String driverPhone,
    required String vehicle,
    required List<String> plugs,
    required int etaMin,
    required String note,
  }) async {
    final List<JsonMap> same = vehicle.isEmpty
        ? const []
        : [
            for (final v in await _api.list('/me/vehicles'))
              if ('${v['brand']} ${v['model']}'.trim() == vehicle) v,
          ];
    final JsonMap? mine =
        same.where((v) => v['active'] == true).firstOrNull ?? same.firstOrNull;
    final JsonMap m = await _api.create('/me/charging-requests', {
      'chargerId': charger.chargerId,
      'vehicleId': mine == null ? null : '${mine['id']}',
      'etaMin': etaMin,
      'note': note.trim(),
    });
    return '${m['id']}';
  }

  Future<void> _do(String id, String action, [JsonMap more = const {}]) =>
      _api.change('POST', _at(id), action, more);

  @override
  Future<void> cancel(String id) => _do(id, 'cancel');
  @override
  Future<void> decline(String id) => _do(id, 'decline');
  @override
  Future<void> accept(String id, {required String hostPhone}) =>
      _do(id, 'accept');
  @override
  Future<void> done(String id, {int? amount}) =>
      _do(id, 'done', {'amount': amount});
}

class TeamVehicleRepository implements VehicleRepository {
  TeamVehicleRepository([TeamApiClient? api])
    : _api = api ?? TeamApiClient.instance;
  final TeamApiClient _api;

  /// The app has one "Van & truck" type, the server has three.
  static const Set<String> _commercial = {'van', 'truck', 'bus'};

  @override
  Stream<List<Vehicle>> watch() => _api.uid == null
      ? const Stream.empty()
      : _api
            .watch(
              '/me/vehicles',
              every: _slow,
              load: () => _orNone(_api.list('/me/vehicles')),
            )
            .map(
              (v) => [
                for (final Object? m in v! as List)
                  ?Vehicle.tryFromMap('${(m! as JsonMap)['id']}', {
                    ...m as JsonMap,
                    if (_commercial.contains(m['type'])) 'type': 'commercial',
                  }),
              ],
            );

  @override
  Future<void> add({
    required VehicleType type,
    required String brand,
    required String model,
    required List<String> plugs,
  }) => _api.create('/me/vehicles', {
    'type': type == VehicleType.commercial ? 'van' : type.name,
    'brand': brand.trim(),
    'model': model.trim(),
    'plugs': plugs,
  });

  @override
  Future<void> setActive(String? id) =>
      _api.post('/me/vehicles/active', {'id': id});

  @override
  Future<void> remove(String id) => _api.delete('/me/vehicles/${_enc(id)}');
}

class TeamSavedRepository implements SavedRepository {
  TeamSavedRepository([TeamApiClient? api])
    : _api = api ?? TeamApiClient.instance;
  final TeamApiClient _api;

  static String _at(String id) => '/me/saved-stations/${_enc(id)}';

  @override
  Stream<List<SavedCharger>> watch() => _api.uid == null
      ? const Stream.empty()
      : _api
            .watch(
              '/me/saved-stations',
              every: _slow,
              load: () => _orNone(_api.pages('/me/saved-stations')),
            )
            .map(
              (v) => [
                for (final Object? m in v! as List)
                  if (_clean(m! as JsonMap) case final JsonMap s)
                    ?SavedCharger.tryFromMap(
                      (s['stationId'] ?? s['id']) as String,
                      s,
                    ),
              ],
            );

  static JsonMap _body(String? tag, String label) => {
    'tag': tag,
    'label': SavedRepository.cut(label.trim(), SavedCharger.maxLabel),
  };

  @override
  Future<void> save(Station s, {String? tag, String label = ''}) =>
      _api.put(_at(s.id), _body(tag, label));

  @override
  Future<void> setTag(String stationId, {String? tag, String label = ''}) =>
      _api.patch(_at(stationId), _body(tag, label));

  @override
  Future<void> remove(String stationId) => _api.delete(_at(stationId));
}

class TeamSessionRepository implements SessionRepository {
  TeamSessionRepository([TeamApiClient? api])
    : _api = api ?? TeamApiClient.instance;
  final TeamApiClient _api;

  /// Only the ones typed in by hand: the screens add Powerbunk charges from
  /// the requests, and the server's list has both.
  @override
  Stream<List<ChargeSession>> watch() => _api.uid == null
      ? const Stream.empty()
      : _api
            .watch(
              '/me/charge-logs',
              every: _slow,
              load: () => _orNone(_api.pages('/me/charge-logs')),
            )
            .map(
              (v) => [
                for (final Object? m in v! as List)
                  if (_clean(m! as JsonMap) case final JsonMap s
                      when s['powerbunk'] != true)
                    ?ChargeSession.tryFromMap(s['id'] as String, s),
              ],
            );

  @override
  Future<void> add({
    required double kwh,
    required int cost,
    required String name,
  }) => _api.create('/me/charge-logs', {
    'kwh': kwh,
    'cost': cost,
    'name': name.trim(),
  });

  @override
  Future<void> delete(String id) => _api.delete('/me/charge-logs/${_enc(id)}');
}

class TeamReportRepository implements ReportRepository {
  TeamReportRepository([TeamApiClient? api])
    : _api = api ?? TeamApiClient.instance;
  final TeamApiClient _api;

  @override
  Future<void> submit({
    required Station station,
    required String reason,
    String note = '',
  }) async {
    try {
      await _api.post('/me/station-reports', {
        'stationId': station.id,
        'reason': reason,
        'note': SavedRepository.cut(note.trim(), 500),
      });
    } on ApiException catch (e) {
      if (e.status == 409) throw const AlreadyReportedException();
      rethrow;
    }
  }
}
