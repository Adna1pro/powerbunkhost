// ignore_for_file: depend_on_referenced_packages
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    show GoogleMapsFlutterPlatform, LatLng;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:powerbunkhost/core/theme.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/charge/station_callout.dart';
import 'package:powerbunkhost/features/charge/trip_panel.dart';
import 'package:powerbunkhost/features/tour/tour_overlay.dart';
import 'package:powerbunkhost/features/tour/tour_store.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/models/home_data.dart';
import 'package:powerbunkhost/models/saved_charger.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/screens/charge_tab.dart';
import 'package:powerbunkhost/screens/host_tab.dart';
import 'package:powerbunkhost/services/engagement_repository.dart';
import 'package:powerbunkhost/services/google_ev_service.dart';
import 'package:powerbunkhost/services/ocm_service.dart';
import 'package:powerbunkhost/services/public_charger_repository.dart';
import 'package:powerbunkhost/services/report_repository.dart';
import 'package:powerbunkhost/services/request_repository.dart';
import 'package:powerbunkhost/services/saved_repository.dart';
import 'package:powerbunkhost/services/station_index.dart';
import 'package:powerbunkhost/services/user_repository.dart';
import 'package:powerbunkhost/services/vehicle_repository.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_map.dart';

/// Pictures of every tip, to look at: SHOTS=folder flutter test ...
final String? _shots = Platform.environment['SHOTS'];

class _Nothing {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Engagement extends _Nothing implements EngagementRepository {
  final List<String> logged = [];
  @override
  Future<void> log(Station s, String kind) async => logged.add(kind);
  @override
  Future<Map<String, int>> totals(List<String> ids) async => {};
}

class _Saved extends _Nothing implements SavedRepository {
  @override
  Stream<List<SavedCharger>> watch() => const Stream.empty();
}

class _Reports extends _Nothing implements ReportRepository {}

class _Users extends _Nothing implements UserRepository {}

class _Ocm extends _Nothing implements OcmService {
  @override
  bool get enabled => false;
}

class _Google extends _Nothing implements GoogleEvService {
  @override
  Future<List<Station>?> near(LatLng p, {double radiusM = 5000}) async => null;
}

class _Requests extends _Nothing implements RequestRepository {
  @override
  Stream<List<ChargeRequest>> watchMine() => const Stream.empty();
}

class _Vehicles extends _Nothing implements VehicleRepository {
  @override
  Stream<List<Vehicle>> watch() => const Stream.empty();
}

class _Public extends _Nothing implements PublicChargerRepository {
  @override
  void near(double lat, double lng) {}
  _Public(this.list);
  final List<Station> list;
  @override
  Stream<List<Station>> watch() => Stream.value(list);
}

class _Index extends StationIndex {
  @override
  Future<void> init() async {}
  @override
  Future<void> refresh() async {}
  @override
  bool get hasFile => isReady;
}

class _Gps extends GeolocatorPlatform with MockPlatformInterfaceMixin {
  _Gps(this.allowed);
  final bool allowed;
  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Future<LocationPermission> checkPermission() async => allowed
      ? LocationPermission.whileInUse
      : LocationPermission.deniedForever;
  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async => Position(
    latitude: 13,
    longitude: 80.2,
    timestamp: DateTime(2026),
    accuracy: 5,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
  @override
  Stream<Position> getPositionStream({LocationSettings? locationSettings}) =>
      const Stream.empty();
}

Station _station(
  String id,
  double lat,
  double lng, {
  bool host = false,
  int? free,
}) => Station(
  id: id,
  name: host ? "Asha's home charger" : 'Tata Power $id',
  address: '4th Main Road, Velachery',
  lat: lat,
  lng: lng,
  connectors: const ['Type 2'],
  ports: 2,
  kwPerPort: const [7, 7],
  kwMax: 7,
  operator: host ? 'Powerbunk' : 'Tata Power',
  source: host ? 'powerbunk' : 'ocm',
  otherNames: const [],
  price: host ? 14 : null,
  hostUid: host ? 'asha' : null,
  accepting: host,
  freeNow: free,
  freeOf: free == null ? null : 2,
);

/// A road from the driver, past "way", to "there", the way Google sends it.
final String _line = () {
  final StringBuffer out = StringBuffer();
  int lat = 0, lng = 0;
  void put(int v) {
    int n = v < 0 ? ~(v << 1) : v << 1;
    for (; n >= 32; n >>= 5) {
      out.writeCharCode((32 | (n & 31)) + 63);
    }
    out.writeCharCode(n + 63);
  }

  for (final (int a, int b) in [
    (1300000, 8020000),
    (1296000, 8020300),
    (1292000, 8021500),
    (1288000, 8021700),
    (1284000, 8023000),
  ]) {
    put(a - lat);
    put(b - lng);
    (lat, lng) = (a, b);
  }
  return out.toString();
}();

Charger _charger(String id, {bool live = false}) => Charger(
  id: id,
  kind: ChargerKind.acCharger,
  property: 'individual',
  lat: 13,
  lng: 80,
  addressTitle: '4th Main Road',
  addressSubtitle: 'Velachery, Chennai',
  locality: 'Velachery',
  status: Charger.approved,
  detailsVersion: 2,
  live: live,
);

HomeData _home([List<Charger> list = const []]) => HomeData(
  chargers: list,
  loading: false,
  hasError: false,
  firstName: 'Asha',
  profileIncomplete: false,
  notifCount: 0,
);

void main() {
  final GlobalKey shot = GlobalKey();
  late FakeMap map;
  late _Engagement log;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('hemanthraj/flutter_compass'),
          (_) async => null,
        );
    for (final (String family, List<String> files) in [
      (
        'PlusJakartaSans',
        [
          for (final w in ['Regular', 'Medium', 'SemiBold'])
            'assets/fonts/PlusJakartaSans-$w.ttf',
        ],
      ),
    ]) {
      final FontLoader font = FontLoader(family);
      for (final String f in files) {
        font.addFont(
          Future.value(ByteData.sublistView(File(f).readAsBytesSync())),
        );
      }
      await font.load();
    }
    const String icons = 'packages/lucide_icons_flutter';
    await (FontLoader('$icons/Lucide300')..addFont(
          rootBundle.load('$icons/assets/build_font/LucideVariable-w300.ttf'),
        ))
        .load();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GoogleMapsFlutterPlatform.instance = map = FakeMap();
    GeolocatorPlatform.instance = _Gps(true);
    log = _Engagement();
  });
  tearDown(() => PbPalette.isDark = false);

  /// Lets both the test's clock and real work (drawing pins) move on.
  Future<void> run(WidgetTester t, int ms) async {
    for (int i = 0; i < ms; i += 50) {
      if (i % 200 == 0) {
        await t.runAsync(() => Future<void>.delayed(Duration.zero));
      }
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  void screen(WidgetTester t, Size size, {double text = 1}) {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    t.view.padding = const FakeViewPadding(top: 36, bottom: 16);
    t.view.viewPadding = const FakeViewPadding(top: 36, bottom: 16);
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Widget app(Widget body) => RepaintBoundary(
    key: shot,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildPbTheme(),
      home: Scaffold(backgroundColor: PbColors.cream, body: body),
    ),
  );

  Future<void> snap(WidgetTester t, String name) async {
    if (_shots == null) return;
    await t.runAsync(() async {
      final RenderRepaintBoundary b =
          shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final ui.Image i = await b.toImage(pixelRatio: 2);
      final ByteData? d = await i.toByteData(format: ui.ImageByteFormat.png);
      File('$_shots/$name.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  }

  final List<Station> around = [
    _station('1', 13.006, 80.206, free: 1),
    _station('2', 13.012, 80.193),
    _station('3', 12.988, 80.212, free: 2),
    _station('4', 13.018, 80.216),
    _station('5', 12.983, 80.188),
    _station('way', 12.92, 80.215, free: 1),
    _station('there', 12.84, 80.23, free: 1),
  ];

  Future<_Index> charge(
    WidgetTester t, {
    List<Station>? stations,
    bool host = true,
    Size size = const Size(390, 844),
    double text = 1,
    VoidCallback? onProfile,
    VoidCallback? onShare,
  }) async {
    screen(t, size, text: text);
    final _Index index = _Index()..addArea(stations ?? around);
    addTearDown(index.dispose);
    await t.pumpWidget(
      MultiProvider(
        providers: [
          Provider<StationIndex>.value(value: index),
          Provider<SavedRepository>.value(value: _Saved()),
          Provider<ReportRepository>.value(value: _Reports()),
          Provider<OcmService>.value(value: _Ocm()),
          Provider<GoogleEvService>.value(value: _Google()),
          Provider<EngagementRepository>.value(value: log),
          Provider<UserRepository>.value(value: _Users()),
          Provider<RequestRepository>.value(value: _Requests()),
          Provider<VehicleRepository>.value(value: _Vehicles()),
          Provider<PublicChargerRepository>.value(
            value: _Public([
              if (host) _station('h', 13.009, 80.201, host: true, free: 1),
            ]),
          ),
        ],
        child: app(
          ChargeTab(
            data: _home(),
            focus: ValueNotifier<String?>(null),
            onAdd: () {},
            onEdit: (_) {},
            onBell: () {},
            onProfile: onProfile ?? () {},
            onShare: onShare,
          ),
        ),
      ),
    );
    // Drawing the pins' pictures takes real time.
    for (int i = 0; i < 40; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await t.pump();
    }
    await run(t, 2000);
    return index;
  }

  Rect target(WidgetTester t) =>
      t.getRect(find.byKey(const ValueKey<String>('tour-target')));

  Future<void> tap(WidgetTester t, String label, [int ms = 900]) async {
    await t.tap(find.text(label));
    await run(t, ms);
  }

  int asked = 0; // calls to Google for a route

  /// A test in which Google Routes answers.
  void online(String name, Future<void> Function(WidgetTester) body) =>
      testWidgets(name, (t) {
        asked = 0;
        return http.runWithClient(
          () => body(t),
          () => MockClient((r) async {
            if (!r.url.host.startsWith('routes.')) return http.Response('', 404);
            asked++;
            return http.Response(
              jsonEncode({
                'routes': [
                  {
                    'duration': '2520s',
                    'distanceMeters': 21000,
                    'polyline': {'encodedPolyline': _line},
                    'legs': [
                      {'duration': '2520s'},
                    ],
                  },
                ],
              }),
              200,
            );
          }),
        );
      });

  group('driver tips', () {
    for (final bool dark in [false, true]) {
      online('all of them, ${dark ? 'dark' : 'light'}', (t) async {
        PbPalette.isDark = dark;
        final String n = dark ? 'dark' : 'light';
        await charge(t);
        expect(find.text('Welcome to Powerbunk'), findsOneWidget);
        expect(find.text('What would you like to do?'), findsOneWidget);
        await run(t, 1400);
        await snap(t, '$n-0');

        await tap(t, 'Find a charger', 1800);
        expect(find.text('Chargers near you'), findsOneWidget);
        expect(find.text('1 of 5'), findsOneWidget);
        expect(find.text('Previous'), findsNothing);
        // On the pin of the host, where the map really drew it.
        final Offset pin = map.at(const LatLng(13.009, 80.201)) + FakeMap.off;
        expect(
          (target(t).center - pin + const Offset(0, 20)).distance,
          lessThan(2),
        );
        await snap(t, '$n-1');

        await tap(t, 'Next');
        expect(find.text('Search any place'), findsOneWidget);
        expect(target(t).height, 68);
        await snap(t, '$n-2');

        await tap(t, 'Next', 2400);
        expect(find.text('Plan a trip'), findsOneWidget);
        expect(
          target(t).contains(t.getCenter(find.byType(TripPanel))),
          isTrue,
        );
        expect(asked, 1);
        await snap(t, '$n-3');

        await tap(t, 'Next', 2400);
        expect(find.text('Know before you go'), findsOneWidget);
        expect(find.byType(TripPanel), findsNothing); // the trip is gone
        expect(find.textContaining('Request asks'), findsOneWidget);
        expect(
          target(t).contains(t.getCenter(find.byType(StationCallout))),
          isTrue,
        );
        await snap(t, '$n-4');
        expect(log.logged, isEmpty); // the tips are not a real visit

        await tap(t, 'Previous', 2400);
        expect(find.byType(TripPanel), findsOneWidget);
        expect(asked, 1); // the same route again, without asking Google
        await tap(t, 'Next', 2400);

        await tap(t, 'Next');
        expect(find.text('Your profile'), findsOneWidget);
        final FadeTransition card = t.widget(
          find
              .ancestor(
                of: find.byType(StationCallout),
                matching: find.byType(FadeTransition),
              )
              .first,
        );
        expect(card.opacity.value, 0); // the charger's card is gone
        expect(find.text('Skip'), findsNothing);
        await snap(t, '$n-5');

        await tap(t, 'Get Started');
        expect(find.byType(TourView), findsNothing);
        expect(find.textContaining('You can see the tips again'), findsNothing);
        expect(map.cam.zoom, lessThan(14)); // home view again
        expect(await const TourStore().seen(TourSet.driver), isTrue);
      });
    }

    testWidgets('Skip ends them for good and says where they are', (t) async {
      await charge(t);
      await tap(t, 'Skip');
      expect(find.byType(TourView), findsNothing);
      expect(find.textContaining('You can see the tips again'), findsOneWidget);
      await snap(t, 'skipped');
      await run(t, 3000);
      expect(find.byType(TourView), findsNothing);
      await t.pumpWidget(const SizedBox());
      await charge(t);
      expect(find.byType(TourView), findsNothing);
    });

    testWidgets('Profile starts them again, without the welcome', (t) async {
      SharedPreferences.setMockInitialValues({TourSet.driver.key: true});
      await charge(t);
      expect(find.byType(TourView), findsNothing);
      TourLauncher.driver!();
      await run(t, 1800);
      expect(find.text('Chargers near you'), findsOneWidget);
      expect(find.text('1 of 5'), findsOneWidget);
    });

    testWidgets('Share my charger opens the Host side, once', (t) async {
      int shared = 0;
      await charge(t, onShare: () => shared++);
      await tap(t, 'Share my charger');
      expect(find.byType(TourView), findsNothing);
      expect(find.textContaining('You can see the tips again'), findsNothing);
      expect(shared, 1);
      await run(t, 3000);
      expect(find.byType(TourView), findsNothing);
    });

    testWidgets('tapping the button itself goes on; Back goes back', (t) async {
      int profile = 0;
      await charge(t, onProfile: () => profile++);
      await tap(t, 'Find a charger', 1800);
      await t.tapAt(target(t).center);
      await run(t, 900);
      expect(find.text('Search any place'), findsOneWidget);
      await t.binding.handlePopRoute();
      await run(t, 1800);
      expect(find.text('Chargers near you'), findsOneWidget);
      // The page under the dark layer can't be tapped.
      await t.tapAt(const Offset(350, 76));
      await run(t, 300);
      expect(find.text('Chargers near you'), findsOneWidget);
      expect(profile, 0);
      await t.binding.handlePopRoute();
      await run(t, 600);
      expect(find.byType(TourView), findsNothing);
    });

    online('Skip on the trip tip: the plain map again', (t) async {
      await charge(t);
      await tap(t, 'Find a charger', 1800);
      await tap(t, 'Next');
      await tap(t, 'Next', 2400);
      expect(find.byType(TripPanel), findsOneWidget);
      await tap(t, 'Skip', 1200);
      expect(find.byType(TripPanel), findsNothing);
      expect(find.byType(TourView), findsNothing);
      expect(map.cam.target.latitude, closeTo(13, 0.05));
    });

    testWidgets('no internet: the trip tip is on the search bar', (t) async {
      await charge(t); // Google doesn't answer here
      await tap(t, 'Find a charger', 1800);
      await tap(t, 'Next');
      await tap(t, 'Next', 5000);
      expect(find.text('Plan a trip'), findsOneWidget);
      expect(find.byType(TripPanel), findsNothing);
      expect(target(t).height, 68);
      await snap(t, 'no-route');
    });

    testWidgets('no host near: the closest charger, honest words', (t) async {
      await charge(t, host: false);
      await tap(t, 'Find a charger', 1800);
      await tap(t, 'Next');
      await tap(t, 'Next', 5000);
      await tap(t, 'Next', 2400);
      expect(find.textContaining('Powerbunk hosts also have'), findsOneWidget);
      expect(find.text('Request'), findsNothing);
      await snap(t, 'no-host');
    });

    testWidgets('pins inside a bubble: the map zooms in first', (t) async {
      await charge(
        t,
        host: false,
        stations: [
          for (int i = 0; i < 12; i++)
            _station('$i', 13.02 + i * 0.0006, 80.21, free: 1),
          _station('far', 13.2, 80.3),
        ],
      );
      expect(map.cam.zoom, lessThan(13));
      await tap(t, 'Find a charger', 2400);
      expect(find.text('Chargers near you'), findsOneWidget);
      expect(map.cam.zoom, greaterThanOrEqualTo(14.5));
      await snap(t, 'zoomed');
    });

    testWidgets('no chargers at all: three tips', (t) async {
      await charge(t, host: false, stations: const []);
      final DateTime end = DateTime.now().add(const Duration(seconds: 12));
      while (find.byType(TourView).evaluate().isEmpty &&
          DateTime.now().isBefore(end)) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await run(t, 400);
      }
      await tap(t, 'Find a charger');
      expect(find.text('1 of 3'), findsOneWidget);
      await tap(t, 'Next');
      expect(find.text('Plan a trip'), findsOneWidget);
      await tap(t, 'Next');
      expect(find.text('3 of 3'), findsOneWidget);
      expect(find.text('Your profile'), findsOneWidget);
    });

    testWidgets('waits while someone is searching', (t) async {
      SharedPreferences.setMockInitialValues({});
      GeolocatorPlatform.instance = _Gps(false);
      await charge(t); // the message about location shows first
      expect(find.byType(TourView), findsNothing);
      await t.tap(find.byType(TextField));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 4200)),
      );
      await run(t, 1500);
      expect(find.byType(TourView), findsNothing);
      await t.binding.handlePopRoute(); // closes the search
      await run(t, 1500);
      expect(find.byType(TourView), findsOneWidget);
    });

    for (final (Size size, double text) in [
      (const Size(320, 568), 1.0),
      (const Size(360, 640), 1.6),
      (const Size(360, 640), 2.0),
      (const Size(800, 1200), 1.0),
    ]) {
      online('fits $size, text x$text', (t) async {
        await charge(t, size: size, text: text);
        final String n = 'fit-${size.width.round()}-$text';
        await snap(t, '$n-0');
        expect(
          t.getRect(find.text('What would you like to do?')).bottom,
          lessThan(t.getRect(find.text('Find a charger')).top),
        );
        for (final String b in ['Find a charger', 'Share my charger', 'Skip']) {
          expect(
            (Offset.zero & size).contains(t.getRect(find.text(b)).bottomRight),
            isTrue,
          );
        }
        await tap(t, 'Find a charger', 2500);
        for (int i = 1; i <= 5; i++) {
          final String next = i == 5 ? 'Get Started' : 'Next';
          expect(find.text('$i of 5'), findsOneWidget);
          await snap(t, '$n-$i');
          final Rect b = t.getRect(find.text(next));
          expect((Offset.zero & size).contains(b.bottomRight), isTrue);
          await tap(t, next, 2500);
        }
        expect(find.byType(TourView), findsNothing);
      });
    }

    testWidgets('no movement when the phone asks for none', (t) async {
      t.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await charge(t);
      expect(find.text('Welcome to Powerbunk'), findsOneWidget);
      await t.pumpAndSettle(); // nothing repeats
    });
  });

  group('host tips', () {
    int added = 0;
    Future<void> host(
      WidgetTester t,
      List<Charger> list, {
      bool active = true,
      Size size = const Size(390, 844),
    }) async {
      screen(t, size);
      added = 0;
      await t.pumpWidget(
        Provider<EngagementRepository>.value(
          value: log,
          child: app(
            HostTab(
              active: active,
              data: _home(list),
              onAdd: () => added++,
              onEdit: (_) {},
              onShowOnMap: (_) {},
              onDetails: (_) {},
              onBell: () {},
              onProfile: () {},
              onMap: () {},
            ),
          ),
        ),
      );
      await run(t, 2000);
    }

    testWidgets('first time: how to list, once', (t) async {
      await host(t, const [], active: false);
      expect(find.byType(TourView), findsNothing); // still on the map
      await host(t, const []);
      expect(find.text('List your charger'), findsOneWidget);
      expect(find.textContaining(' of '), findsNothing);
      await snap(t, 'host-1');
      await tap(t, 'Got it');
      expect(find.byType(TourView), findsNothing);
      expect(added, 0);
      await t.pumpWidget(const SizedBox());
      await host(t, const []);
      expect(find.byType(TourView), findsNothing);
    });

    testWidgets('the highlighted button does its job', (t) async {
      await host(t, const []);
      await t.tapAt(target(t).center);
      await run(t, 600);
      expect(find.byType(TourView), findsNothing);
      expect(added, 1);
    });

    testWidgets('a charger goes live: two tips, scrolled to', (t) async {
      final List<Charger> many = [
        for (int i = 0; i < 6; i++) _charger('c$i', live: true),
      ];
      await host(t, [_charger('c0')]);
      expect(find.byType(TourView), findsNothing); // in review: nothing yet
      await host(t, many);
      expect(find.text('You are live'), findsOneWidget);
      expect(
        target(t).contains(t.getCenter(find.text('Accepting requests'))),
        isTrue,
      );
      await snap(t, 'host-2');
      await tap(t, 'Next', 2500);
      expect(find.text('Your earnings'), findsOneWidget);
      expect(target(t).contains(t.getCenter(find.text('This month'))), isTrue);
      await snap(t, 'host-3');
      await tap(t, 'Previous', 1500);
      expect(find.text('You are live'), findsOneWidget);
      await tap(t, 'Skip');
      expect(find.textContaining('You can see the tips again'), findsOneWidget);
    });

    testWidgets('one live charger, small phone', (t) async {
      await host(t, [_charger('a', live: true)], size: const Size(320, 568));
      await snap(t, 'host-small-1');
      await tap(t, 'Next', 2000);
      await snap(t, 'host-small-2');
      await tap(t, 'Got it');
      expect(find.byType(TourView), findsNothing);
    });

    testWidgets('Profile replays the one that fits', (t) async {
      SharedPreferences.setMockInitialValues({
        for (final TourSet s in TourSet.values) s.key: true,
      });
      await host(t, [_charger('a')]);
      TourLauncher.host!();
      await run(t, 900);
      expect(find.text('List your charger'), findsOneWidget);
      expect(target(t).contains(t.getCenter(find.text('Add'))), isTrue);
    });
  });
}
