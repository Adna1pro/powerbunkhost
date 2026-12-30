import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/services/station_match.dart';
import 'package:powerbunkhost/services/station_photo_service.dart';
import 'package:powerbunkhost/widgets/station_card.dart';
import 'package:powerbunkhost/widgets/station_photos.dart';
import 'package:shared_preferences/shared_preferences.dart';

const double _lat = 12.9716, _lng = 80.2209;

/// [m] metres north of the test station.
double _north(double m) => _lat + m / 111320;

Station _station({
  String id = 'pbin_1',
  String name = 'Tata Power charging station',
  String? operator = 'Tata Power',
  String address = '',
  String source = 'pbin',
}) => Station(
  id: id,
  name: name,
  address: address,
  lat: _lat,
  lng: _lng,
  connectors: const ['CCS2'],
  ports: 2,
  kwPerPort: const [],
  kwMax: 60,
  operator: operator,
  source: source,
  otherNames: const [],
);

PlaceCandidate _place(String name, double metres, [String? id]) =>
    PlaceCandidate(id: id ?? name, name: name, lat: _north(metres), lng: _lng);

/// Google, with one place and [photos] photos of it.
class _Google {
  _Google({this.photos = 2, this.name = 'Tata Power Charging Station'});

  int photos;
  String name;
  int status = 200;
  final Set<String> gone = {};
  final List<http.Request> calls = [];

  int count(String part) =>
      calls.where((r) => r.url.path.contains(part)).length;
  int get searches => count('searchText');
  int get pictures => count('/media');
  int get details => calls.length - searches - pictures;

  late final http.Client client = MockClient((r) async {
    calls.add(r);
    if (status != 200) return http.Response('{}', status);
    final Map<String, Object> photoList = {
      'photos': [
        for (int i = 0; i < photos; i++)
          {
            'name': 'places/P1/photos/$i',
            'authorAttributions': [
              {'displayName': 'Asha $i', 'uri': '//maps.google.com/u/$i'},
            ],
          },
      ],
    };
    Object body;
    if (r.url.path.endsWith('searchText')) {
      body = {
        'places': [
          {
            'id': 'P1',
            'displayName': {'text': name},
            'location': {'latitude': _north(20), 'longitude': _lng},
            ...photoList,
          },
        ],
      };
    } else if (r.url.path.endsWith('/media')) {
      body = {'photoUri': 'https://img.example/${r.url.pathSegments[4]}'};
    } else {
      if (gone.contains(r.url.pathSegments.last)) {
        return http.Response('{}', 404);
      }
      body = {'id': 'P1', ...photoList};
    }
    return http.Response(jsonEncode(body), 200);
  });
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('matching a station to a Google place', () {
    String? match(Station s, List<PlaceCandidate> p) => matchPlace(s, p)?.id;

    test('same operator close by', () {
      expect(match(_station(), [_place('TATA Power - EV Charger', 60)]),
          isNotNull);
      expect(match(_station(), [_place('TATA Power - EV Charger', 120)]),
          isNull);
    });

    test('spellings of one operator are the same', () {
      expect(
        match(
          _station(name: 'IOCL Anand Fuels', operator: 'Indian Oil'),
          [_place('IndianOil EV Charging Station', 30)],
        ),
        isNotNull,
      );
      expect(
        match(
          _station(name: 'Jiobp Embassy', operator: 'Jio-bp Pulse Charge'),
          [_place('Jio-bp pulse Charging Station', 30)],
        ),
        isNotNull,
      );
    });

    test('another operator is never accepted, however close', () {
      expect(match(_station(), [_place('Statiq Charging Station', 1)]), isNull);
      expect(
        match(
          _station(name: 'Tata Power Phoenix Marketcity'),
          [_place('Zeon Charging Phoenix Marketcity', 5)],
        ),
        isNull,
      );
    });

    test('a generic name proves nothing', () {
      expect(
        match(
          _station(name: 'Charging station', operator: null),
          [_place('EV Charging Station', 2)],
        ),
        isNull,
      );
    });

    test('same operator, two different sites next to each other', () {
      final Station s = _station(name: 'Tata Power Taj Coromandel');
      expect(match(s, [_place('Tata Power Marriott', 70)]), isNull);
      expect(match(s, [_place('Tata Power Taj Coromandel', 150)]), isNotNull);
    });

    test('the area name alone is not enough', () {
      final Station s = _station(
        name: 'Velachery charging station',
        operator: null,
        address: '100 Feet Road, Velachery, Chennai',
      );
      expect(match(s, [_place('Greenvolt Velachery', 10)]), isNull);
    });

    test('an own name matches without a known operator', () {
      final Station s = _station(name: 'Akshaya Residency', operator: null);
      expect(match(s, [_place('Akshaya Residency EV Charger', 20)]),
          isNotNull);
    });

    test('an operator we have no spellings for', () {
      final Station s = _station(
        name: 'Voltran charging station',
        operator: 'Voltran',
      );
      expect(match(s, [_place('Voltran EV Charging', 30)]), isNotNull);
      expect(match(s, [_place('Greenvolt EV Charging', 3)]), isNull);
    });

    test('two that fit equally well: neither', () {
      expect(
        match(_station(), [
          _place('Tata Power Charging Station', 20, 'a'),
          _place('Tata Power EV Charger', 35, 'b'),
        ]),
        isNull,
      );
      expect(
        match(_station(), [
          _place('Tata Power Charging Station', 70, 'far'),
          _place('Tata Power EV Charger', 5, 'near'),
        ]),
        'near',
      );
    });
  });

  group('asking Google', () {
    StationPhotoService service(_Google g, {DateTime Function()? now}) =>
        StationPhotoService(client: g.client, hasKey: true, now: now);

    test('one search, then the kept Place ID, also after a restart', () async {
      final _Google g = _Google();
      final StationPhotoService a = service(g);
      final List<StationPhoto> p = await a.photosOf(_station());
      expect(p, hasLength(2));
      expect(p.first.author, 'Asha 0');
      expect(p.first.authorUrl, 'https://maps.google.com/u/0');
      await a.photosOf(_station());
      expect(g.calls, hasLength(1));

      expect(await service(g).photosOf(_station()), hasLength(2));
      expect(g.searches, 1);
      expect(g.details, 1);
      // Nothing but the Place ID is kept.
      final String kept = (await SharedPreferences.getInstance()).getString(
        'station_place_ids_v1',
      )!;
      expect((jsonDecode(kept) as Map).keys, ['pbin_1']);
      expect(kept, isNot(contains('photos')));
    });

    test('"not on Google" is remembered for a month', () async {
      final _Google g = _Google(name: 'Statiq Charging Station');
      DateTime now = DateTime(2026, 12, 30);
      expect(await service(g, now: () => now).photosOf(_station()), isEmpty);
      expect(await service(g, now: () => now).photosOf(_station()), isEmpty);
      expect(g.searches, 1);
      now = now.add(const Duration(days: 31));
      await service(g, now: () => now).photosOf(_station());
      expect(g.searches, 2);
    });

    test('a place Google removed is looked up again', () async {
      final _Google g = _Google();
      await service(g).photosOf(_station());
      g.gone.add('P1');
      expect(await service(g).photosOf(_station()), hasLength(2));
      expect(g.searches, 2);
    });

    test("Google's own stations need no search", () async {
      final _Google g = _Google();
      final Station s = _station(id: 'g_P1', source: 'google');
      expect(await service(g).photosOf(s), hasLength(2));
      expect(g.searches, 0);
      expect(g.calls.single.url.path, '/v1/places/P1');
    });

    test("a host's charger is never looked up", () async {
      final _Google g = _Google();
      final Station s = _station(id: 'pb_1', source: 'powerbunk');
      expect(await service(g).photosOf(s), isEmpty);
      expect(g.calls, isEmpty);
    });

    test('a failure is not remembered', () async {
      final _Google g = _Google()..status = 403;
      final StationPhotoService s = service(g);
      await expectLater(
        s.photosOf(_station()),
        throwsA(isA<StationPhotoException>()),
      );
      g.status = 200;
      expect(await s.photosOf(_station()), hasLength(2));
    });

    test('at most five photos, and no key in the link', () async {
      final _Google g = _Google(photos: 9);
      final StationPhotoService s = service(g);
      final List<StationPhoto> p = await s.photosOf(_station());
      expect(p, hasLength(5));
      await s.imageUrl(p.first);
      await s.imageUrl(p.first);
      expect(g.pictures, 1);
      expect(g.calls.last.url.queryParameters.keys, isNot(contains('key')));
    });
  });

  group('in the details', () {
    Future<void> show(WidgetTester t, _Google g, {Station? station}) async {
      final Station s = station ?? _station();
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView(
              children: [
                StationCard(
                  embedded: true,
                  station: s,
                  distance: '1.2 km',
                  saved: false,
                  savedText: '',
                  onClose: () {},
                  onDirections: () {},
                  onSave: () {},
                  onShare: () {},
                  onReport: () {},
                  onStreetView: () {},
                  photos: StationPhotos(
                    station: s,
                    service: StationPhotoService(
                      client: g.client,
                      hasKey: true,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      for (int i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('only the photo in view is asked for', (t) async {
      final _Google g = _Google(photos: 3);
      await show(t, g);
      expect(find.text('1/3'), findsOneWidget);
      expect(g.pictures, 1);
      await t.fling(find.byType(PageView), const Offset(-400, 0), 1500);
      for (int i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('2/3'), findsOneWidget);
      expect(g.pictures, 2);
      expect(find.text('Directions'), findsOneWidget);
    });

    testWidgets('no photo: a panel says so, details stay', (t) async {
      await show(t, _Google(photos: 0));
      expect(find.text('No photo of this station yet'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
      expect(find.text('60 kW'), findsOneWidget);
    });

    testWidgets('a failure can be tried again', (t) async {
      final _Google g = _Google()..status = 500;
      await show(t, g);
      expect(find.text("Couldn't load photos"), findsOneWidget);
      g.status = 200;
      await t.tap(find.text('Try again'));
      for (int i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('1/2'), findsOneWidget);
    });

    testWidgets('fits a small phone with large text', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      t.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAllTestValues);
      final _Google g = _Google()..status = 500;
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                StationPhotos(
                  station: _station(),
                  service: StationPhotoService(client: g.client, hasKey: true),
                ),
              ],
            ),
          ),
        ),
      );
      for (int i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(t.takeException(), isNull);
      expect(find.text('Try again').hitTestable(), findsOneWidget);
    });
  });
}
