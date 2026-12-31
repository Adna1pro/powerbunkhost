import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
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
    show RegStatus, Registration;
import 'package:powerbunkhost/services/api/api_client.dart';
import 'package:powerbunkhost/services/charger_repository.dart';
import 'package:powerbunkhost/services/engagement_repository.dart';
import 'package:powerbunkhost/services/ev_catalog_sync.dart';
import 'package:powerbunkhost/services/public_charger_repository.dart';
import 'package:powerbunkhost/services/report_repository.dart';
import 'package:powerbunkhost/services/request_repository.dart';
import 'package:powerbunkhost/services/saved_repository.dart';
import 'package:powerbunkhost/services/session_repository.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/services/vehicle_repository.dart';

// The same repositories as in lib/services, but reading and writing MySQL
// through the Powerbunk API. main.dart picks these when API_BASE_URL is set;
// the screens don't know the difference.
//
// The server always works on the signed-in person, so the uid the screens
// pass in is not sent.

typedef JsonMap = Map<String, dynamic>;

const Duration _slow = Duration(minutes: 1); // lists only this person changes

List<JsonMap> _maps(Object? v) => [
  for (final Object? m in v! as List) m! as JsonMap,
];
String _id(JsonMap m) => m['id'] as String;
String _enc(String s) => Uri.encodeComponent(s);

class ApiUserRepository implements UserRepository {
  ApiUserRepository([ApiClient? api]) : _api = api ?? ApiClient.instance;
  final ApiClient _api;

  static AppUser? _user(Object? v) =>
      v == null ? null : AppUser.fromMap((v as JsonMap)['id'] as String, v);

  Future<AppUser> _sync(User u, [String? phone]) async => _user(
    await _api.post('/me/sync', {
      'name': u.displayName,
      'email': u.email,
      'photoUrl': u.photoURL,
      'phone': phone,
    }),
  )!;

  @override
  Future<AppUser> ensureUser(User fbUser, {String? phone}) =>
      _sync(fbUser, phone);

  @override
  Future<AppUser> syncFromAuth(User u) => _sync(u);

  @override
  Future<void> setPhone(
    String uid,
    String phoneE164, {
    bool verified = false, // the server reads this from the sign-in token
    bool acceptedTerms = false,
  }) async {
    await _api.put('/me/phone', {'phone': phoneE164});
    if (acceptedTerms) await _api.put('/me/terms', {});
  }

  @override
  Stream<Set<String>> watchBlocked(String uid) =>
      _api.watch('/me/blocked').map((v) => {for (final m in _maps(v)) _id(m)});

  @override
  Future<void> block(String uid, String otherUid) =>
      _api.put('/me/blocked/${_enc(otherUid)}', {});

  @override
  Future<void> unblock(String uid, String otherUid) =>
      _api.delete('/me/blocked/${_enc(otherUid)}');

  @override
  Stream<AppUser?> watchUser(String uid) => _api.watch('/me').map(_user);

  @override
  Stream<List<AppNotification>> watchNotifications(String uid) => _api
      .watch('/me/notifications')
      .map(
        (v) => [for (final m in _maps(v)) AppNotification.fromMap(_id(m), m)],
      );

  @override
  Future<AppUser?> getUser(String uid) async => _user(await _api.get('/me'));

  @override
  Future<void> updateProfile(
    String uid, {
    required String name,
    required String email,
    String? photoUrl,
    bool setPhoto = false,
  }) => _api.patch('/me', {
    'name': name,
    'email': email,
    if (setPhoto) 'photoUrl': photoUrl,
  });

  @override
  Future<void> setAccepting(String uid, bool on) =>
      _api.put('/me/accepting', {'accepting': on});

  @override
  Future<void> deleteNotification(String uid, String id) =>
      _api.delete('/me/notifications/${_enc(id)}');

  @override
  Future<void> deleteUserData(String uid) => _api.delete('/me');
}

class ApiChargerRepository implements ChargerRepository {
  ApiChargerRepository([ApiClient? api]) : _api = api ?? ApiClient.instance;
  final ApiClient _api;

  static String _at(String id) => '/me/chargers/${_enc(id)}';

  Future<JsonMap> _get(String id) async =>
      (await _api.get(_at(id)))! as JsonMap;

  @override
  Stream<List<Charger>> watchChargers(String uid) => _api
      .watch('/me/chargers')
      .map((v) => [for (final m in _maps(v)) Charger.fromMap(_id(m), m)]);

  @override
  Future<void> setCustomName(String uid, String chargerId, String name) =>
      _api.put('${_at(chargerId)}/name', {'name': name.trim()});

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
    final m =
        (await _api.post('/me/chargers', {
              'basics': ChargerBasics(
                kind: kind,
                property: property,
                lat: lat,
                lng: lng,
                addressTitle: addressTitle,
                addressSubtitle: addressSubtitle,
                locality: locality,
              ).toMap(),
              'notification': {
                'title': 'Charger added',
                'body': ChargerRepository.addedText(kind, locality),
              },
            }))!
            as JsonMap;
    return Charger.fromMap(_id(m), m);
  }

  @override
  PhotoStore? photosFor(String id) => null;

  @override
  RegistrationRepository registrationFor(String uid, String id) =>
      _ApiRegistrationRepository(_api, _at(id));

  @override
  Future<Charger> startChange(
    String uid,
    String chargerId,
    ChargerBasics next,
  ) async {
    final JsonMap m = await _get(chargerId);
    final Charger current = Charger.fromMap(chargerId, m);
    await _api.post('${_at(chargerId)}/change', {
      'basics': next.toMap(),
      'details': detailsForChange(
        next: next,
        currentKind: current.kind,
        currentProperty: current.property,
        details: m['details'],
        draft: m['draft'],
      ),
    });
    return current.withBasics(next);
  }

  @override
  Future<JsonMap?> loadChangeDetails(String uid, String id) async {
    final Object? draft = (await _get(id))['draft'];
    final Object? d = draft is Map ? draft['details'] : null;
    return d is Map && d.isNotEmpty ? JsonMap.from(d) : null;
  }

  @override
  Future<void> saveChangeDetails(String uid, String id, JsonMap details) =>
      _api.put('${_at(id)}/draft/details', {'details': details});

  @override
  Future<void> submitChange(String uid, String id, JsonMap details) =>
      _api.post('${_at(id)}/draft/submit', {'details': details});

  @override
  Future<void> discardChange(String uid, String id) =>
      _api.delete('${_at(id)}/draft');

  @override
  Future<void> announceStage(String uid, Charger c) async {
    final StageNews? news = StageNews.of(c);
    if (news == null) return;
    await _api.post('${_at(c.id)}/announce', {
      'stage': news.key,
      'type': news.type.name,
      'title': news.title,
      'body': news.body,
    });
  }

  @override
  Future<JsonMap> loadDetails(String uid, String id) async {
    final Object? d = (await _get(id))['details'];
    return d is Map ? JsonMap.from(d) : {};
  }

  @override
  Future<void> setLive(String uid, String id, bool live) =>
      _api.put('${_at(id)}/live', {'live': live});

  @override
  Future<void> setGunInService(
    String uid,
    String id,
    String gunId,
    bool inService,
  ) => _api.put('${_at(id)}/guns/${_enc(gunId)}', {'inService': inService});

  @override
  Future<void> setPrice(String uid, String id, int price) =>
      _api.put('${_at(id)}/price', {'price': price});

  @override
  Future<void> deleteCharger(String uid, String chargerId) =>
      _api.delete(_at(chargerId));

  @override
  Future<void> deleteAllChargers(String uid) => _api.delete('/me/chargers');
}

/// Phase 2 answers of a new charger.
class _ApiRegistrationRepository implements RegistrationRepository {
  _ApiRegistrationRepository(this._api, this._path);
  final ApiClient _api;
  final String _path;

  @override
  Future<Registration?> load() async =>
      FirestoreRegistrationRepository.fromCharger(
        await _api.get(_path) as JsonMap?,
      );

  @override
  Future<void> save(Registration r) => _api.put('$_path/details', {
    'details': r.toJson(),
    'submit': r.status == RegStatus.finalReview,
  });
}

class ApiPublicChargerRepository extends PublicChargerRepository {
  ApiPublicChargerRepository([ApiClient? api])
    : _api = api ?? ApiClient.instance;
  final ApiClient _api;

  @override
  Stream<List<Station>> watch() => _api
      .watch('/public-chargers', every: const Duration(seconds: 20))
      .map(
        (v) => [
          for (final m in _maps(v))
            ?PublicChargerRepository.toStation(_id(m), m),
        ],
      );

  @override
  Future<void> write(String id, JsonMap data) =>
      _api.put('/public-chargers/${_enc(id)}', data);

  @override
  Future<void> erase(String id) => _api.delete('/public-chargers/${_enc(id)}');
}

class ApiEngagementRepository implements EngagementRepository {
  ApiEngagementRepository([ApiClient? api]) : _api = api ?? ApiClient.instance;
  final ApiClient _api;
  final Set<String> _done = {}; // already sent in this session

  @override
  Future<void> log(Station s, String kind) async {
    final String? uid = _api.uid;
    if (!s.isPowerbunk || uid == null || s.hostUid == uid) return;
    final String day = EngagementRepository.dayOf(DateTime.now());
    if (!_done.add('$uid/${s.chargerId}/$day/$kind')) return;
    try {
      await _api.post('/public-chargers/${_enc(s.chargerId)}/events', {
        'kind': kind,
        'day': day,
      });
    } catch (e) {
      debugPrint('[engagement] $kind: $e');
    }
  }

  @override
  Future<Map<String, int>> totals(List<String> chargerIds) async {
    final Map<String, int> out = {
      for (final String k in EngagementRepository.kinds) k: 0,
    };
    if (chargerIds.isEmpty) return out;
    try {
      final m =
          (await _api.get('/me/engagement?ids=${_enc(chargerIds.join(','))}'))!
              as JsonMap;
      return {for (final k in out.keys) k: (m[k] as num?)?.toInt() ?? 0};
    } catch (e) {
      debugPrint('[engagement] totals: $e');
      return out;
    }
  }
}

class ApiRequestRepository implements RequestRepository {
  ApiRequestRepository([ApiClient? api]) : _api = api ?? ApiClient.instance;
  final ApiClient _api;

  static List<ChargeRequest> _list(Object? v) => [
    for (final m in _maps(v)) ?ChargeRequest.tryFromMap(_id(m), m),
  ];

  @override
  Stream<List<ChargeRequest>> watchMine() => _api.uid == null
      ? const Stream.empty()
      : _api.watch('/requests/mine').map(_list);

  @override
  Stream<List<ChargeRequest>> watchHosting(String uid) =>
      _api.watch('/requests/hosting').map(_list);

  @override
  Stream<ChargeRequest?> watchOne(String id) => _api
      .watch('/requests/${_enc(id)}', every: const Duration(seconds: 5))
      .map((v) => ChargeRequest.tryFromMap(id, v as JsonMap?));

  @override
  Future<String> send({
    required Station charger,
    required String driverName,
    required String driverPhone,
    required String vehicle,
    required List<String> plugs,
    required int etaMin,
    required String note,
  }) async => _id(
    (await _api.post('/requests', {
          'chargerId': charger.chargerId,
          'driverName': driverName.trim(),
          'driverPhone': driverPhone,
          'vehicle': vehicle,
          'plugs': plugs,
          'etaMin': etaMin,
          'note': note.trim(),
        }))!
        as JsonMap,
  );

  Future<void> _set(String id, RequestStatus s, [JsonMap? more]) =>
      _api.post('/requests/${_enc(id)}/status', {'status': s.name, ...?more});

  @override
  Future<void> cancel(String id) => _set(id, RequestStatus.cancelled);
  @override
  Future<void> decline(String id) => _set(id, RequestStatus.declined);
  @override
  Future<void> accept(String id, {required String hostPhone}) =>
      _set(id, RequestStatus.accepted, {'hostPhone': hostPhone});
  @override
  Future<void> done(String id, {int? amount}) =>
      _set(id, RequestStatus.done, {'amount': amount});
}

class ApiVehicleRepository implements VehicleRepository {
  ApiVehicleRepository([ApiClient? api]) : _api = api ?? ApiClient.instance;
  final ApiClient _api;

  @override
  Stream<List<Vehicle>> watch() => _api.uid == null
      ? const Stream.empty()
      : _api
            .watch('/me/vehicles', every: _slow)
            .map(
              (v) => [for (final m in _maps(v)) ?Vehicle.tryFromMap(_id(m), m)],
            );

  @override
  Future<void> add({
    required VehicleType type,
    required String brand,
    required String model,
    required List<String> plugs,
  }) => _api.post('/me/vehicles', {
    'type': type.name,
    'brand': brand.trim(),
    'model': model.trim(),
    'plugs': plugs,
  });

  @override
  Future<void> setActive(String? id) =>
      _api.put('/me/vehicles/active', {'id': id});

  @override
  Future<void> remove(String id) => _api.delete('/me/vehicles/${_enc(id)}');
}

class ApiSavedRepository implements SavedRepository {
  ApiSavedRepository([ApiClient? api]) : _api = api ?? ApiClient.instance;
  final ApiClient _api;

  static String _at(String id) => '/me/saved/${_enc(id)}';

  @override
  Stream<List<SavedCharger>> watch() => _api.uid == null
      ? const Stream.empty()
      : _api
            .watch('/me/saved', every: _slow)
            .map(
              (v) => [
                for (final m in _maps(v)) ?SavedCharger.tryFromMap(_id(m), m),
              ],
            );

  @override
  Future<void> save(Station s, {String? tag, String label = ''}) =>
      _api.put(_at(s.id), {
        'name': SavedRepository.cut(s.name, 190),
        'address': SavedRepository.cut(s.address, 290),
        'lat': s.lat,
        'lng': s.lng,
        'tag': tag,
        'label': SavedRepository.cut(label.trim(), SavedCharger.maxLabel),
      });

  @override
  Future<void> setTag(String stationId, {String? tag, String label = ''}) =>
      _api.patch(_at(stationId), {
        'tag': tag,
        'label': SavedRepository.cut(label.trim(), SavedCharger.maxLabel),
      });

  @override
  Future<void> remove(String stationId) => _api.delete(_at(stationId));
}

class ApiSessionRepository implements SessionRepository {
  ApiSessionRepository([ApiClient? api]) : _api = api ?? ApiClient.instance;
  final ApiClient _api;

  @override
  Stream<List<ChargeSession>> watch() => _api.uid == null
      ? const Stream.empty()
      : _api
            .watch('/me/sessions', every: _slow)
            .map(
              (v) => [
                for (final m in _maps(v)) ?ChargeSession.tryFromMap(_id(m), m),
              ],
            );

  @override
  Future<void> add({
    required double kwh,
    required int cost,
    required String name,
  }) => _api.post('/me/sessions', {
    'kwh': kwh,
    'cost': cost,
    'name': name.trim(),
  });

  @override
  Future<void> delete(String id) => _api.delete('/me/sessions/${_enc(id)}');
}

class ApiReportRepository implements ReportRepository {
  ApiReportRepository([ApiClient? api]) : _api = api ?? ApiClient.instance;
  final ApiClient _api;

  @override
  Future<void> submit({
    required Station station,
    required String reason,
    String note = '',
  }) async {
    try {
      await _api.post('/me/reports', {
        'stationId': station.id,
        'stationName': SavedRepository.cut(station.name, 190),
        'source': station.source,
        'lat': station.lat,
        'lng': station.lng,
        'reason': reason,
        'note': SavedRepository.cut(note.trim(), 500),
      });
    } on ApiException catch (e) {
      if (e.code == 'already_reported') throw const AlreadyReportedException();
      rethrow;
    }
  }
}

class ApiEvCatalogSync extends EvCatalogSync {
  ApiEvCatalogSync([ApiClient? api]) : _api = api ?? ApiClient.instance;
  final ApiClient _api;

  @override
  Future<int> fetchVersion() async =>
      (((await _api.get('/ev-models/version'))! as JsonMap)['version'] as num)
          .toInt();

  @override
  Future<List<JsonMap>> fetchModels() async =>
      _maps(await _api.get('/ev-models'));
}
