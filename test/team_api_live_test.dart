import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/p2/features/phase2/data/photo_store.dart';
import 'package:powerbunkhost/p2/features/phase2/models/gun.dart';
import 'package:powerbunkhost/p2/features/phase2/models/models.dart' as p2;
import 'package:powerbunkhost/services/api/team_api_client.dart';
import 'package:powerbunkhost/services/api/team_api_repositories.dart';
import 'package:powerbunkhost/services/report_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's calls against the team's real server and MySQL, on this
/// computer only. Skipped unless the address is given:
///   flutter test test/team_api_live_test.dart \
///     --dart-define=TEAM_LIVE=http://127.0.0.1:5000/api/v1
/// The server must run with test sign-ins ("t.host.x", "t.driver.x",
/// "t.admin.x"), never with real accounts.
const String _base = String.fromEnvironment('TEAM_LIVE');

TeamApiClient _as(String who) => TeamApiClient(
  baseUrl: _base,
  uid: () => who,
  token: ({bool fresh = false}) async => 't.$who.x',
);

Future<Map<String, dynamic>> _admin(
  String method,
  String path, [
  Object? body,
]) async {
  final r = http.Request(method, Uri.parse('$_base/admin$path'))
    ..headers.addAll({
      'authorization': 'Bearer t.admin.x',
      'content-type': 'application/json',
    });
  if (body != null) r.body = jsonEncode(body);
  final res = await http.Response.fromStream(await r.send());
  final out = jsonDecode(res.body) as Map<String, dynamic>;
  if (res.statusCode >= 300) throw StateError('$method $path: ${res.body}');
  return out;
}

/// What the admin panel does: read the charger, then decide on that version.
Future<void> _decide(
  String id,
  String action, [
  Map<String, Object>? more,
]) async {
  final c = (await _admin('GET', '/chargers/$id'))['record'] as Map;
  await _admin('POST', '/chargers/$id/$action', {
    'expectedVersion': c['recordVersion'],
    ...?more,
  });
}

/// A plain grey picture, big enough for the server.
Future<List<int>> _png() async {
  final rec = ui.PictureRecorder();
  ui.Canvas(rec).drawColor(const ui.Color(0xFF888888), ui.BlendMode.src);
  final img = await rec.endRecording().toImage(600, 400);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'add a charger, approve it, see it on the map, charge there',
    () async {
      HttpOverrides.global = null; // flutter_test blocks the network otherwise
      SharedPreferences.setMockInitialValues({});
      final hostApi = _as('host'), driverApi = _as('driver');
      final users = TeamUserRepository(hostApi);
      final chargers = TeamChargerRepository(hostApi);
      await users.setPhone('host', '+919000000001', verified: true);
      await TeamUserRepository(driverApi).setPhone('driver', '+919000000002');
      expect((await users.getUser('host'))!.uid, 'host');

      Future<Charger> now(String id) async =>
          (await chargers.watchChargers('host').first).firstWhere(
            (c) => c.id == id,
          );

      // 1. Add, first review.
      final String id = (await chargers.addCharger(
        'host',
        kind: ChargerKind.acCharger,
        property: 'individual',
        lat: 13.01,
        lng: 80.02,
        addressTitle: '1 Main Road',
        addressSubtitle: 'Chennai',
        locality: 'Adyar',
      )).id;
      expect((await now(id)).stage, ChargerStage.review);
      await _decide(id, 'approve');
      expect((await now(id)).stage, ChargerStage.addDetails);

      // 2. Details, draft then final review.
      final reg = chargers.registrationFor('host', id);
      final file = File('${Directory.systemTemp.createTempSync().path}/a.png')
        ..writeAsBytesSync(await _png());
      final store = chargers.photosFor(id);
      final a = await store.upload(file.path, PhotoKind.charger);
      final b = await store.upload(file.path, PhotoKind.parking);
      expect((await http.get(Uri.parse(a.url))).statusCode, 200);
      p2.Photo kept(StoredPhoto p) =>
          p2.Photo(path: file.path, state: p2.PhotoState.ok, id: p.id);
      final p2.Registration full = p2.Registration(
        name: 'Blue gate',
        vehicles: const {'4w'},
        amenities: const {'wifi'},
        parking: [kept(b)],
        common: const p2.Availability(mode: p2.AvMode.flex),
        status: p2.RegStatus.draft,
        chargers: [
          p2.Charger(
            id: 'c1',
            p1: p2.Phase1Charger.wallbox,
            cat: p2.ChargerCat.acWallbox,
            conn: const ['type2'],
            price: 13,
            guns: const [Gun(id: 'A', connector: 'type2')],
            serial: 'ABC123',
            photos: [kept(a)],
          ),
        ],
      );
      await reg.save(full);
      expect((await now(id)).stage, ChargerStage.detailsInProgress);
      final back = (await reg.load())!;
      expect((back.name, back.common.mode), ('Blue gate', p2.AvMode.flex));
      expect(back.vehicles, {'4w'});
      // Links the server made work, and are accepted again when saved.
      expect(back.parking.single.path, contains(b.id));
      expect(
        (await http.get(Uri.parse(back.parking.single.path))).statusCode,
        200,
      );
      await reg.save(back.copyWith(status: p2.RegStatus.finalReview));
      expect((await now(id)).stage, ChargerStage.finalCheck);

      // 3. Changes asked, sent again, approved, switched on.
      await _decide(id, 'reject', {'rejectionReason': 'Check parking'});
      expect((await now(id)).stage, ChargerStage.changesNeeded);
      final fix = (await reg.load())!;
      expect(fix.correction, 'Check parking');
      await reg.save(fix.copyWith(status: p2.RegStatus.finalReview));
      await _decide(id, 'approve');
      expect((await now(id)).stage, ChargerStage.verified);
      await chargers.setLive('host', id, true);
      await chargers.setPrice('host', id, 14);
      final live = await now(id);
      expect((live.stage, live.price), (ChargerStage.live, 14));

      // 4. The driver sees it on the map.
      final map = TeamPublicChargerRepository(driverApi)..near(13.0, 80.0);
      final Station s = (await map.watch().first).firstWhere(
        (s) => s.chargerId == id,
      );
      expect((s.lat, s.price), (13.01, 14));
      expect(s.connectors, ['Type 2']);

      // 5. Save it, count a view, report it.
      final saved = TeamSavedRepository(driverApi);
      await saved.save(s, tag: 'Home');
      await saved.setTag(s.id, tag: 'Office', label: 'Work');
      final sv = (await saved.watch().first).firstWhere(
        (x) => x.stationId == s.id,
      );
      expect((sv.tag, sv.label), ('Office', 'Work'));
      await TeamEngagementRepository(driverApi).log(s, 'view');
      final Map<String, int> seen = await TeamEngagementRepository(
        hostApi,
      ).totals([id]);
      expect((seen['view']! > 0, seen['save']! > 0), (true, true));
      final reports = TeamReportRepository(driverApi);
      await reports.submit(station: s, reason: 'other', note: 'test');
      await expectLater(
        reports.submit(station: s, reason: 'closed'),
        throwsA(isA<AlreadyReportedException>()),
      );

      // 6. Vehicle, request, accept, done.
      final cars = TeamVehicleRepository(driverApi);
      await cars.add(
        type: VehicleType.car,
        brand: 'Tata',
        model: 'Nexon EV',
        plugs: ['CCS2', 'Type 2'],
      );
      final rq = TeamRequestRepository(driverApi);
      final host = TeamRequestRepository(hostApi);
      final String req = await rq.send(
        charger: s,
        driverName: 'x',
        driverPhone: 'x',
        vehicle: 'Tata Nexon EV',
        plugs: const [],
        etaMin: 15,
        note: 'hi',
      );
      final ChargeRequest got = (await host.watchHosting('host').first)
          .firstWhere((x) => x.id == req);
      expect(
        (got.vehicle, got.price, got.driverPhone),
        ('Tata Nexon EV', 14, '+919000000002'),
      );
      await host.accept(req, hostPhone: '');
      expect((await rq.watchOne(req).first)!.hostPhone, '+919000000001');
      await host.done(req, amount: 140);
      expect((await rq.watchOne(req).first)!.amount, 140);

      // 7. History, notifications, clean-up.
      final logs = TeamSessionRepository(driverApi);
      await logs.add(kwh: 4.5, cost: 65, name: 'Mall');
      final log = (await logs.watch().first).first;
      expect((log.name, log.kwh, log.cost), ('Mall', 4.5, 65));
      await logs.delete(log.id);
      final notes = await users.watchNotifications('host').first;
      expect(notes, isNotEmpty);
      await users.deleteNotification('host', notes.first.id);
      await saved.remove(s.id);
      await cars.remove((await cars.watch().first).first.id);
      await chargers.setLive('host', id, false);
      expect((await now(id)).stage, ChargerStage.verified);
    },
    skip: _base.isEmpty ? 'needs the team\'s server' : false,
  );
}
