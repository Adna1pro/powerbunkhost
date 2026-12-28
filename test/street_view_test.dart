import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:powerbunkhost/services/street_view.dart';
import 'package:powerbunkhost/widgets/map_controls.dart';

void main() {
  const LatLng chennai = LatLng(13.0827, 80.2707);

  test('the link opens the street photo closest to the point', () {
    final Uri u = StreetView.link(chennai);
    expect(u.host, 'www.google.com');
    expect(u.path, '/maps/@');
    expect(u.queryParameters, {
      'api': '1',
      'map_action': 'pano',
      'viewpoint': '13.0827,80.2707',
    });
  });

  group('the photo check only blocks on a clear "no photos"', () {
    Future<bool> check(String body, [int code = 200]) => StreetView.hasNoPhotos(
      chennai,
      client: MockClient((_) async => http.Response(body, code)),
    );

    test('no photos', () async {
      expect(await check('{ "status" : "ZERO_RESULTS" }'), isTrue);
    });
    test('photos found', () async {
      expect(await check('{"status": "OK"}'), isFalse);
    });
    test('key not allowed yet', () async {
      expect(await check('{"status": "REQUEST_DENIED"}'), isFalse);
      expect(await check('', 403), isFalse);
    });
    test('offline or slow', () async {
      expect(
        await StreetView.hasNoPhotos(
          chennai,
          client: MockClient((_) async => throw http.ClientException('off')),
        ),
        isFalse,
      );
      expect(
        await StreetView.hasNoPhotos(
          chennai,
          timeout: const Duration(milliseconds: 20),
          client: MockClient((_) async {
            await Future<void>.delayed(const Duration(milliseconds: 200));
            return http.Response('{"status": "ZERO_RESULTS"}', 200);
          }),
        ),
        isFalse,
      );
    });
  });

  testWidgets('layers sheet: Street View closes it; the rest still works', (
    t,
  ) async {
    // A small phone.
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    int opened = 0;
    MapType? type;
    bool? traffic;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showMapLayersSheet(
                context,
                type: MapType.normal,
                traffic: false,
                onType: (v) => type = v,
                onTraffic: (v) => traffic = v,
                streetViewAt: 'Middle of the map',
                onStreetView: () => opened++,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('Satellite'));
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(type, MapType.satellite);
    expect(traffic, isTrue);
    expect(opened, 0);

    await t.tap(find.text('Street View'));
    await t.pumpAndSettle();
    expect(opened, 1);
    expect(find.text('Map type'), findsNothing);
  });
}
