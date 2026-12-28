import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:powerbunkhost/features/charge/charge_map_layer.dart';
import 'package:powerbunkhost/features/charge/charge_models.dart';
import 'package:powerbunkhost/features/charge/trip_logic.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/services/routes_service.dart';

/// Choosing between the routes of a trip.
void main() {
  // Google's own sample line, 3 points.
  const String line = r'_p~iF~ps|U_ulLnnqC_mqNvxq`@';

  Map<String, Object> route(String road, int seconds, String label) => {
    'duration': '${seconds}s',
    'distanceMeters': 1000,
    'description': road,
    'routeLabels': [label],
    'polyline': {'encodedPolyline': line},
    'legs': [
      {'duration': '${seconds}s'},
    ],
  };

  /// Runs [RoutesService.drive] against a fake Google; gives what was sent.
  Future<(Map<String, dynamic>, List<RouteResult>)> ask({
    List<LatLng> via = const [],
    LatLng? pass,
    int passAt = 0,
  }) async {
    late Map<String, dynamic> sent;
    final List<RouteResult> got = await http.runWithClient(
      () => RoutesService().drive(
        const LatLng(13, 80),
        const LatLng(12, 80),
        via: via,
        pass: pass,
        passAt: passAt,
      ),
      () => MockClient((req) async {
        sent = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'routes': [
              route('Highway', 900, 'DEFAULT_ROUTE'),
              route('Coast Road', 800, 'DEFAULT_ROUTE_ALTERNATE'),
              {'duration': '5s'}, // no line: skipped
            ],
          }),
          200,
        );
      }),
    );
    return (sent, got);
  }

  test('without stops it asks for alternatives, fastest first', () async {
    final (Map<String, dynamic> sent, List<RouteResult> got) = await ask();
    expect(sent['computeAlternativeRoutes'], true);
    expect(sent.containsKey('intermediates'), false);
    expect([for (final r in got) r.road], ['Coast Road', 'Highway']);
    expect([for (final r in got) r.isDefault], [false, true]);
    expect(got.first.points, hasLength(3));
  });

  test('with stops it keeps to the picked road, without stopping', () async {
    final (Map<String, dynamic> sent, _) = await ask(
      via: const [LatLng(12.8, 80), LatLng(12.2, 80)],
      pass: const LatLng(12.5, 80.1),
      passAt: 1,
    );
    expect(sent.containsKey('computeAlternativeRoutes'), false);
    final List<dynamic> mid = sent['intermediates'] as List<dynamic>;
    expect([for (final m in mid) (m as Map)['via']], [null, true, null]);
  });

  test('the fastest route with chargers comes first', () {
    expect(firstRoute([0, 4, 3]), 1);
    expect(firstRoute([2, 4, 3]), 0);
    expect(firstRoute([0, 0]), 0);
  });

  // Two roads from north to south: one straight, one 10 km further east.
  final List<LatLng> straight = [
    for (int i = 0; i <= 100; i++) LatLng(13 - i * 0.005, 80),
  ];
  final List<LatLng> east = [
    straight.first,
    for (int i = 5; i <= 95; i++) LatLng(13 - i * 0.005, 80.09),
    straight.last,
  ];
  Station st(String id, double lat, double lng) => Station(
    id: id,
    name: id,
    address: '',
    lat: lat,
    lng: lng,
    connectors: const ['CCS2'],
    ports: 1,
    kwPerPort: const [],
    kwMax: 60,
    operator: null,
    source: 'ocm',
    otherNames: const [],
  );

  test('chargers along a route: near it only, in driving order', () {
    final List<NearItem> r = chargersAlong(straight, [
      st('late', 12.6, 80.001),
      st('early', 12.9, 80.01),
      st('off', 12.8, 80.03), // 3 km away
      st('north', 13.5, 80),
    ]);
    expect([for (final i in r) i.hit!.station.id], ['early', 'late']);
    expect(r.first.km, closeTo(11.1, 0.4));
    expect(r.first.detourKm, closeTo(1.1, 0.1));
  });

  test('on a short trip less counts as "at destination"', () {
    expect(destinationKm(100), 5);
    expect(destinationKm(5), 1);
  });

  test('the point that keeps the picked road is on that road only', () {
    final ({LatLng pos, double km}) p = pointOnlyOn(east, [straight])!;
    expect(p.pos.longitude, 80.09);
    expect(pointOnlyOn(straight, [straight]), isNull);

    // Before the first stop that comes later on the road.
    const LatLng early = LatLng(12.95, 80.09), late = LatLng(12.55, 80.09);
    expect(passBefore(east, 30, [early, late]), 1);
    expect(passBefore(east, 30, [early]), 1);
    expect(passBefore(east, 30, [late]), 0);
    // A stop far from the road: the driver left it.
    expect(passBefore(east, 30, [const LatLng(12.7, 80.3)]), isNull);
  });

  test('the other routes are lines you can tap, under the picked one', () {
    final RouteResult a = RouteResult(straight, 1, 1);
    final RouteResult b = RouteResult(east, 1, 1);
    RouteResult? tapped;
    final lines = buildRoutePolylines(
      a,
      others: [b],
      onPick: (r) => tapped = r,
    );
    final other = lines.firstWhere((l) => l.polylineId.value == 'other_0');
    final picked = lines.firstWhere((l) => l.polylineId.value == 'route');
    expect(other.zIndex, lessThan(picked.zIndex));
    other.onTap!();
    expect(tapped, same(b));
  });
}
