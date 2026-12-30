import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/models/charge_session.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/models/charger_change.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/p2/features/phase2/models/gun.dart';
import 'package:powerbunkhost/p2/features/phase2/models/models.dart' as p2;
import 'package:powerbunkhost/services/api/api_client.dart';
import 'package:powerbunkhost/services/api/team_api_repositories.dart';
import 'package:powerbunkhost/services/report_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/team_api_stand_in.dart';

Station station(String id, {String source = 'powerbunk'}) => Station(
  id: id,
  name: 'S',
  address: '',
  lat: 13,
  lng: 80,
  connectors: const [],
  ports: 1,
  kwPerPort: const [],
  kwMax: null,
  operator: null,
  source: source,
  otherNames: const [],
);

const p2.Registration answers = p2.Registration(
  name: 'Blue gate',
  vehicles: {'4w'},
  amenities: {'wifi'},
  common: p2.Availability(mode: p2.AvMode.flex),
  status: p2.RegStatus.draft,
  chargers: [
    p2.Charger(
      id: 'c1',
      p1: p2.Phase1Charger.wallbox,
      cat: p2.ChargerCat.acWallbox,
      conn: ['type2'],
      price: 13,
      guns: [Gun(id: 'A', connector: 'type2')],
      serial: 'ABC123',
      photos: [
        p2.Photo(path: 'https://img.test/a.jpg', state: p2.PhotoState.ok),
        p2.Photo(path: '/data/local.jpg', state: p2.PhotoState.failed),
      ],
    ),
  ],
);

Matcher refused(String code) =>
    throwsA(isA<ApiException>().having((e) => e.code, 'code', code));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TeamApiStandIn server;
  late TeamChargerRepository chargers;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = TeamApiStandIn();
    server.fixed['GET /me/profile'] = {
      'success': true,
      'user': {
        'id': '12',
        'uid': 'me',
        'name': 'Asha K',
        'email': null,
        'phone': null,
        'accepting': false,
      },
    };
    chargers = TeamChargerRepository(server.client);
  });

  Future<Charger> add({ChargerKind kind = ChargerKind.acCharger}) =>
      chargers.addCharger(
        'me',
        kind: kind,
        property: 'individual',
        lat: 13.01,
        lng: 80.02,
        addressTitle: '1 Main Road',
        addressSubtitle: 'Chennai',
        locality: 'Adyar',
      );
  Future<Charger> now(String id) async =>
      (await chargers.watchChargers('me').first).firstWhere((c) => c.id == id);

  group('calls', () {
    test('an expired sign-in is renewed once', () async {
      server.rejectTokens = 1;
      await TeamUserRepository(server.client).getUser('me');
      expect(server.seen.last.headers['authorization'], 'Bearer token-1');
      server.rejectTokens = 2;
      await expectLater(
        TeamUserRepository(server.client).getUser('me'),
        refused('INVALID_TOKEN'),
      );
    });

    test('every page of a list is read', () async {
      for (var i = 0; i < 5; i++) {
        server.logs.add({'id': '$i', 'kwh': 1, 'cost': 10, 'name': 'x'});
      }
      final list = await TeamSessionRepository(server.client).watch().first;
      expect(list, hasLength(5));
    });

    test('a retry after a lost answer does not add twice', () async {
      final repo = TeamVehicleRepository(server.client);
      Future<void> go() => repo.add(
        type: VehicleType.car,
        brand: 'Tata',
        model: 'Nexon EV',
        plugs: ['CCS2'],
      );
      server.loseAnswerOnce.add('POST /me/vehicles');
      await expectLater(go(), throwsA(anything));
      await go();
      expect(server.vehicles, hasLength(1));
      await go(); // a second, separate one
      expect(server.vehicles, hasLength(2));
    });
  });

  group('account', () {
    test('the app keeps using the Firebase uid, not the SQL number', () async {
      final u = (await TeamUserRepository(server.client).getUser('me'))!;
      expect((u.uid, u.email, u.phone, u.accepting), ('me', '', '', false));
    });

    test('a phone that is not on the sign-in is not shown as saved', () async {
      server.fixed['POST /auth/sync'] = {
        'success': true,
        'guest': false,
        'user': {'id': '12', 'uid': 'me', 'phone': null},
      };
      await expectLater(
        TeamUserRepository(server.client).setPhone('me', '+911'),
        refused('PHONE_VERIFICATION_REQUIRED'),
      );
      expect(server.tokenRenewals, 1);
    });

    test('a failed account deletion is an error, never a success', () async {
      await expectLater(
        TeamUserRepository(server.client).deleteUserData('me'),
        refused('NOT_FOUND'),
      );
      expect(server.calls, ['DELETE /me']);
    });
  });

  group('chargers', () {
    test('adding one registers the host and the property first', () async {
      final c = await add();
      expect(server.calls.where((e) => e.startsWith('POST')), [
        'POST /me/host',
        'POST /me/properties',
        'POST /me/chargers',
      ]);
      expect(server.bodyOf('POST /me/chargers')['p1'], 'wallbox');
      expect(c.displayName('x'), "Asha's AC Charger at Adyar");
      expect(c.stage, ChargerStage.review);
      expect((await add()).displayName('x'), "Asha's AC Charger 2 at Adyar");
    });

    test('a retry reuses the property', () async {
      server.loseAnswerOnce.add('POST /me/chargers');
      await expectLater(add(), throwsA(anything));
      await add();
      expect(server.properties, hasLength(1));
      expect(server.chargers, hasLength(1));
    });

    test('their stages become the app stages', () async {
      final id = (await add()).id;
      const want = {
        'p1Review': ChargerStage.review,
        'p1Approved': ChargerStage.addDetails,
        'p1Rejected': ChargerStage.rejected,
        'draft': ChargerStage.detailsInProgress,
        'finalReview': ChargerStage.finalCheck,
        'corrections': ChargerStage.changesNeeded,
        'verified': ChargerStage.verified,
        'suspended': ChargerStage.suspended,
        'something new': ChargerStage.review,
      };
      for (final e in want.entries) {
        server.chargers.single['stage'] = e.key;
        expect((await now(id)).stage, e.value, reason: e.key);
      }
    });

    test(
      'details wait on the phone until the first review is passed',
      () async {
        final id = (await add()).id;
        final repo = chargers.registrationFor('me', id);
        await repo.save(answers);
        expect((await repo.load())!.name, 'Blue gate');
        expect(server.chargers.single['price'], isNull);
        await expectLater(
          repo.save(answers.copyWith(status: p2.RegStatus.finalReview)),
          refused('STATE_CONFLICT'),
        );

        server.chargers.single['stage'] = 'p1Approved';
        final kept = (await repo.load())!;
        expect(kept.chargers.single.price, 13);
        await repo.save(kept.copyWith(status: p2.RegStatus.finalReview));
        expect((await now(id)).stage, ChargerStage.finalCheck);
        expect(server.properties.single['vehicles'], ['4w']);
        final sent = server.bodyOf('POST /me/chargers/$id/submit');
        expect(sent['photos'], ['https://img.test/a.jpg']);
        expect(sent['availability']['mode'], 'flex');
      },
    );

    test('saved details come back as the same answers', () async {
      final id = (await add()).id;
      server.chargers.single['stage'] = 'p1Approved';
      final repo = chargers.registrationFor('me', id);
      await repo.save(answers);
      final r = (await repo.load())!;
      expect(r.name, 'Blue gate');
      expect(r.vehicles, {'4w'});
      expect(r.amenities, {'wifi'});
      expect(r.common.mode, p2.AvMode.flex);
      expect(r.status, p2.RegStatus.draft);
      final c = r.chargers.single;
      expect(
        (c.cat, c.price, c.serial),
        (p2.ChargerCat.acWallbox, 13, 'ABC123'),
      );
      expect((c.conn.single, c.guns.single.connector), ('type2', 'type2'));
      expect(c.photos.single.state, p2.PhotoState.ok);
    });

    test('an approved charger: live, price and plugs', () async {
      final id = (await add()).id;
      server.chargers.single['stage'] = 'p1Approved';
      await chargers.registrationFor('me', id).save(answers);
      server.chargers.single['stage'] = 'verified';
      await chargers.setLive('me', id, true);
      await chargers.setPrice('me', id, 15);
      await chargers.setGunInService('me', id, 'A', false);
      final c = await now(id);
      expect((c.stage, c.price, c.gunCount), (ChargerStage.live, 15, 1));
      expect(server.chargers.single['guns'][0]['inService'], false);
    });

    test('the server announces stages, the app does not', () async {
      final id = (await add()).id;
      server.chargers.single['stage'] = 'verified';
      server.seen.clear();
      await chargers.announceStage('me', await now(id));
      expect(server.calls.where((c) => !c.startsWith('GET')), isEmpty);
    });

    group('a change to a live charger', () {
      late String id;
      late ChargerBasics same;
      setUp(() async {
        id = (await add()).id;
        server.chargers.single['stage'] = 'p1Approved';
        await chargers.registrationFor('me', id).save(answers);
        server.chargers.single.addAll({'stage': 'verified', 'online': true});
        same = const ChargerBasics(
          kind: ChargerKind.acCharger,
          property: 'individual',
          lat: 13.01,
          lng: 80.02,
          addressTitle: '1 Main Road',
          addressSubtitle: 'Chennai',
          locality: 'Adyar',
        );
      });

      test('stays on the phone until it is sent', () async {
        await chargers.startChange('me', id, same);
        final Map<String, dynamic> d = (await chargers.loadChangeDetails(
          'me',
          id,
        ))!;
        d['chargers'][0]['price'] = 16;
        await chargers.saveChangeDetails('me', id, d);
        var c = await now(id);
        expect((c.stage, c.price), (ChargerStage.live, 13));
        expect(c.pendingChange, isNotNull);

        await chargers.submitChange('me', id, d);
        c = await now(id);
        expect((c.stage, c.price), (ChargerStage.finalCheck, 16));
        expect(c.pendingChange, isNull);
      });

      test('can be thrown away', () async {
        await chargers.startChange('me', id, same);
        await chargers.discardChange('me', id);
        expect((await now(id)).pendingChange, isNull);
      });

      test('a move is refused while their API cannot do it', () async {
        final moved = ChargerBasics.fromMap({...same.toMap(), 'lat': 12.5})!;
        await chargers.startChange('me', id, moved);
        await expectLater(
          chargers.submitChange('me', id, answers.toJson()),
          refused('NOT_FOUND'),
        );
        final c = await now(id);
        expect((c.stage, c.lat), (ChargerStage.live, 13.01));
        expect(c.pendingChange, isNotNull);
      });
    });
  });

  test('vans and trucks are sent as van and read as commercial', () async {
    final repo = TeamVehicleRepository(server.client);
    await repo.add(
      type: VehicleType.commercial,
      brand: 'Tata',
      model: 'Ace EV',
      plugs: [],
    );
    expect(server.vehicles.single['type'], 'van');
    server.vehicles.single['type'] = 'truck';
    expect((await repo.watch().first).single.type, VehicleType.commercial);
  });

  group('requests', () {
    test('sending names the driver\'s vehicle by its id', () async {
      server.vehicles.add({'id': '7', 'brand': 'Tata', 'model': 'Nexon EV'});
      final id = await TeamRequestRepository(server.client).send(
        charger: station('pb_3'),
        driverName: 'A',
        driverPhone: '+91',
        vehicle: 'Tata Nexon EV',
        plugs: const ['CCS2'],
        etaMin: 15,
        note: ' hi ',
      );
      expect(id, server.requests.single['id']);
      final sent = server.bodyOf('POST /me/charging-requests')
        ..remove('clientRef');
      expect(sent, {
        'chargerId': '3',
        'vehicleId': '7',
        'etaMin': 15,
        'note': 'hi',
      });
    });

    test('answers carry the current version', () async {
      server.requests.add({
        'id': '5',
        'recordVersion': '4',
        'status': 'pending',
        'price': 13,
      });
      final repo = TeamRequestRepository(server.client);
      await repo.accept('5', hostPhone: '+91');
      await repo.done('5', amount: 130);
      final r = (await repo.watchOne('5').first)!;
      expect((r.status.name, r.amount), ('done', 130));
      expect(server.bodyOf('POST /me/charging-requests/5/done'), {
        'expectedVersion': '5',
        'amount': 130,
      });
    });
  });

  test('Powerbunk charges are not counted twice in the history', () async {
    server.logs.addAll([
      {'id': 'request:5', 'kwh': 10, 'cost': 130, 'powerbunk': true},
      {
        'id': '9',
        'kwh': '4.5',
        'cost': '65',
        'name': 'Mall',
        'powerbunk': false,
      },
    ]);
    final List<ChargeSession> l = await TeamSessionRepository(
      server.client,
    ).watch().first;
    expect((l.single.name, l.single.kwh, l.single.cost), ('Mall', 4.5, 65));
  });

  test('host chargers come from the area the map shows', () async {
    server.fixed['GET /me/chargers'] = {
      'success': true,
      'records': [
        {'id': '3'},
      ],
    };
    server.fixed['GET /me/blocked'] = {
      'success': true,
      'records': [
        {
          'id': 'uid-b',
          'chargerIds': ['4'],
        },
      ],
    };
    server.fixed['GET /stations/nearby'] = {
      'success': true,
      'records': [
        for (final n in ['3', '4', '5'])
          {
            'id': 'pb_$n',
            'chargerId': n,
            'name': 'Host $n',
            'lat': 13,
            'lng': 80.5,
            'connectors': ['CCS2'],
            'ports': 2,
            'price': 18,
            'accepting': true,
            'busy': false,
          },
      ],
    };
    final repo = TeamPublicChargerRepository(server.client);
    final Future<List<Station>> first = repo.watch().first;
    await pumpEventQueue();
    expect(server.seen, isEmpty); // no place known yet
    repo.near(13, 80);
    final List<Station> got = await first;
    expect([for (final s in got) s.hostUid], ['me', 'uid-b', null]);
    expect(
      (got.last.id, got.last.chargerId, got.last.price),
      ('pb_5', '5', 18),
    );
    final q = server.seen
        .firstWhere((r) => r.url.path.endsWith('nearby'))
        .url
        .queryParameters;
    expect(
      (q['source'], q['lat'], q['radiusKm']),
      ('powerbunk', '13.0', '200'),
    );
  });

  test('a second, different report of a station says so', () async {
    server.fixed.clear();
    final repo = TeamReportRepository(server.client);
    server.conflictOn = 'POST /me/station-reports';
    await expectLater(
      repo.submit(
        station: station('s1', source: 'ocm'),
        reason: 'closed',
      ),
      throwsA(isA<AlreadyReportedException>()),
    );
  });

  test('saved stations are known by the map id', () async {
    server.fixed['GET /me/saved-stations'] = {
      'success': true,
      'records': [
        {'id': '1', 'stationId': 'ocm/7', 'name': 'A', 'lat': 1, 'lng': 2},
      ],
    };
    server.fixed['PUT /me/saved-stations/ocm%2F7'] = {'success': true};
    final repo = TeamSavedRepository(server.client);
    expect((await repo.watch().first).single.stationId, 'ocm/7');
    await repo.save(station('ocm/7'), tag: 'Home');
    expect(server.bodyOf('PUT /me/saved-stations/ocm%2F7'), {
      'tag': 'Home',
      'label': '',
    });
  });

  test('notifications keep their charger, whose id is a number', () async {
    server.fixed['GET /me/notifications'] = {
      'success': true,
      'records': [
        {
          'id': 8,
          'type': 'chargerLive',
          'title': 'T',
          'body': 'B',
          'chargerId': 3,
        },
      ],
      'pagination': {'page': 1, 'limit': 100, 'total': 1, 'totalPages': 1},
    };
    final n = (await TeamUserRepository(
      server.client,
    ).watchNotifications('me').first).single;
    expect((n.id, n.chargerId, n.type.name), ('8', '3', 'chargerLive'));
  });
}
