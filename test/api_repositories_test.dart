import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/services/api/api_client.dart';
import 'package:powerbunkhost/services/api/api_repositories.dart';

/// A small pretend server: one vehicle list that writes can change.
class _Server {
  final List<http.Request> seen = [];
  List<Map<String, Object?>> vehicles = [
    {
      'id': 'v1',
      'type': 'car',
      'brand': 'Tata',
      'model': 'Nexon EV',
      'plugs': ['CCS2'],
      'active': true,
      'addedAt': '2026-12-28T10:00:00.123456Z',
    },
  ];
  Map<String, Object?> other = {};

  late final ApiClient client = ApiClient(
    baseUrl: 'http://test',
    uid: () => 'me',
    token: () async => 'token-1',
    client: MockClient((req) async {
      seen.add(req);
      final String p = req.url.path;
      if (req.method == 'DELETE' && p.startsWith('/v1/me/vehicles/')) {
        vehicles = [];
        return http.Response('', 204);
      }
      if (p == '/v1/me/vehicles') {
        return http.Response(jsonEncode(vehicles), 200);
      }
      final Object? o = other[p];
      return o == null
          ? http.Response('{"error":"not_allowed","message":"No"}', 403)
          : http.Response.bytes(utf8.encode(jsonEncode(o)), 200);
    }),
  );
}

void main() {
  testWidgets('a list loads, and refreshes right after a write', (t) async {
    final server = _Server();
    final repo = ApiVehicleRepository(server.client);
    final List<List<Vehicle>> got = [];
    final sub = repo.watch().listen(got.add);
    await t.pump(const Duration(milliseconds: 10));
    expect(got.single.single.name, 'Tata Nexon EV');
    expect(
      got.single.single.addedAt!.toUtc(),
      DateTime.utc(2026, 12, 28, 10, 0, 0, 123, 456),
    );
    expect(server.seen.first.headers['authorization'], 'Bearer token-1');

    // Nothing changed: asked again, but the screen is not rebuilt.
    await t.pump(const Duration(minutes: 1));
    await t.pump(const Duration(milliseconds: 10));
    expect(server.seen.length, 2);
    expect(got.length, 1);

    await repo.remove('v1');
    await t.pump(const Duration(milliseconds: 10));
    expect(got.last, isEmpty);

    // A second listener gets the last value without waiting.
    final List<List<Vehicle>> second = [];
    final sub2 = repo.watch().listen(second.add);
    await t.pump();
    expect(second.single, isEmpty);

    // Nobody listens: no more questions to the server.
    unawaited(sub.cancel());
    unawaited(sub2.cancel());
    final int n = server.seen.length;
    await t.pump(const Duration(minutes: 5));
    expect(server.seen.length, n);
  });

  test('chargers and requests are read like Firestore documents', () async {
    final server = _Server();
    server.other = {
      '/v1/me/chargers/c1': {
        'id': 'c1',
        'kind': 'dcFast',
        'lat': 13, // a whole number arrives without ".0"
        'lng': 80.5,
        'status': 'approved',
        'detailsVersion': 2,
        'live': false,
        'details': {
          'chargers': [
            {
              'price': 18,
              'guns': [
                {'id': 'g', 'connector': 'ccs2'},
              ],
            },
          ],
        },
      },
      '/v1/me/chargers/c1/announce': {},
    };
    final repo = ApiChargerRepository(server.client);
    expect((await repo.loadDetails('me', 'c1'))['chargers'], hasLength(1));

    final c = Charger.fromMap(
      'c1',
      server.other['/v1/me/chargers/c1']! as Map<String, dynamic>,
    );
    expect(c.stage, ChargerStage.verified);
    expect((c.lat, c.price, c.plugs.single), (13.0, 18, 'CCS2'));
    await repo.announceStage('me', c);
    expect(jsonDecode(server.seen.last.body), {
      'stage': 'live',
      'type': 'chargerLive',
      'title': 'Your charger is live',
      'body': 'Your DC Fast Charger is verified and live.',
    });

    final r = ChargeRequest.tryFromMap('r', {
      'status': 'done',
      'updatedAt': '2026-12-28T10:00:00.000000Z',
    })!;
    expect(r.updatedAt!.toUtc(), DateTime.utc(2026, 12, 28, 10));
  });

  test("a refusal carries the server's reason", () async {
    await expectLater(
      ApiRequestRepository(_Server().client).cancel('r1'),
      throwsA(isA<ApiException>().having((e) => e.code, 'code', 'not_allowed')),
    );
  });
}
