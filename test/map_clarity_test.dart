// ignore_for_file: depend_on_referenced_packages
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
    show GoogleMapsFlutterPlatform;
import 'package:powerbunkhost/core/theme.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/charge/charge_search_bar.dart';
import 'package:powerbunkhost/features/charge/charge_sheet.dart';
import 'package:powerbunkhost/features/charge/search_hints.dart';
import 'package:powerbunkhost/features/charge/station_callout.dart';
import 'package:powerbunkhost/features/tour/tour_store.dart';
import 'package:powerbunkhost/models/home_data.dart';
import 'package:powerbunkhost/models/station.dart';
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
import 'support/fake_services.dart';

/// Pictures to look at: SHOTS=folder flutter test test/map_clarity_test.dart
final String? _shots = Platform.environment['SHOTS'];

Station _station(String id, double lat, double lng, {int? free}) => Station(
  id: id,
  name: 'Tata Power $id',
  address: '4th Main Road, Velachery',
  lat: lat,
  lng: lng,
  connectors: const ['CCS2'],
  ports: 2,
  kwPerPort: const [50, 50],
  kwMax: 50,
  operator: 'Tata Power',
  source: 'ocm',
  otherNames: const [],
  freeNow: free,
  freeOf: free == null ? null : 2,
);

HomeData _home({int notifs = 0}) => HomeData(
  chargers: const [],
  loading: false,
  hasError: false,
  firstName: 'Asha',
  profileIncomplete: false,
  notifCount: notifs,
);

void main() {
  final GlobalKey shot = GlobalKey();

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('hemanthraj/flutter_compass'),
          (_) async => null,
        );
    final FontLoader font = FontLoader('PlusJakartaSans');
    for (final String w in ['Regular', 'Medium', 'SemiBold']) {
      font.addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/PlusJakartaSans-$w.ttf').readAsBytesSync(),
          ),
        ),
      );
    }
    await font.load();
    const String icons = 'packages/lucide_icons_flutter';
    await (FontLoader('$icons/Lucide300')..addFont(
          rootBundle.load('$icons/assets/build_font/LucideVariable-w300.ttf'),
        ))
        .load();
  });

  setUp(() {
    // The first-time tips have been seen: they have their own test.
    SharedPreferences.setMockInitialValues({
      for (final TourSet s in TourSet.values) s.key: true,
    });
    GoogleMapsFlutterPlatform.instance = FakeMap();
    GeolocatorPlatform.instance = FakeGps(true);
  });
  tearDown(() => PbPalette.isDark = false);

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
  ];

  Future<void> map(
    WidgetTester t, {
    List<Station>? stations,
    Size size = const Size(390, 844),
    double text = 1,
    int notifs = 0,
  }) async {
    screen(t, size, text: text);
    final FakeIndex index = FakeIndex()..addArea(stations ?? around);
    addTearDown(index.dispose);
    await t.pumpWidget(
      MultiProvider(
        providers: [
          Provider<StationIndex>.value(value: index),
          Provider<SavedRepository>.value(value: FakeSaved()),
          Provider<ReportRepository>.value(value: FakeReports()),
          Provider<OcmService>.value(value: FakeOcm()),
          Provider<GoogleEvService>.value(value: FakeGoogle()),
          Provider<EngagementRepository>.value(value: FakeEngagement()),
          Provider<UserRepository>.value(value: FakeUsers()),
          Provider<RequestRepository>.value(value: FakeRequests()),
          Provider<VehicleRepository>.value(value: FakeVehicles()),
          Provider<PublicChargerRepository>.value(value: FakePublic(const [])),
        ],
        child: app(
          ChargeTab(
            data: _home(notifs: notifs),
            focus: ValueNotifier<String?>(null),
            onAdd: () {},
            onEdit: (_) {},
            onBell: () {},
            onProfile: () {},
          ),
        ),
      ),
    );
    await run(t, 2000);
  }

  double drawer(WidgetTester t) => t
      .widget<DraggableScrollableSheet>(find.byType(DraggableScrollableSheet))
      .controller!
      .size;
  final Finder preview = find.byType(ChargeNearPreview);
  Finder inPreview(String text) =>
      find.descendant(of: preview, matching: find.text(text));

  group('Chargers nearby', () {
    for (final bool dark in [false, true]) {
      testWidgets('the closest charger shows on the map, '
          '${dark ? 'dark' : 'light'}', (t) async {
        PbPalette.isDark = dark;
        await map(t);
        await snap(t, 'map-${dark ? 'dark' : 'light'}');
        final Rect first = t.getRect(inPreview('Tata Power 1'));
        expect(first.bottom, lessThan(844 - 16));
        // The next one is cut off by the screen: there is more to pull up.
        final Rect second = t.getRect(inPreview('Tata Power 2'));
        expect(second.top, lessThan(844));
        expect(find.text('See all').hitTestable(), findsOneWidget);
        // Most of the screen is still map.
        expect(drawer(t), lessThan(0.33));
      });
    }

    testWidgets('pull up opens the list, pull down brings the map back', (
      t,
    ) async {
      await map(t);
      final double closed = drawer(t);
      // Starting on the charger itself, where people will put their thumb.
      await t.flingFrom(
        t.getCenter(inPreview('Tata Power 1')),
        const Offset(0, -120),
        900,
      );
      await run(t, 900);
      expect(drawer(t), 1);
      await snap(t, 'list');
      await t.flingFrom(const Offset(195, 400), const Offset(0, 250), 1200);
      await run(t, 900);
      expect(drawer(t), closeTo(closed, 0.001));
    });

    testWidgets('"See all" opens the list', (t) async {
      await map(t);
      await t.tap(find.text('See all'));
      await run(t, 900);
      expect(drawer(t), 1);
    });

    testWidgets('a tap on the charger picks it on the map', (t) async {
      await map(t);
      final double closed = drawer(t);
      await t.tap(inPreview('Tata Power 1'));
      await run(t, 2500);
      expect(drawer(t), closeTo(closed, 0.001));
      final StationCallout card = t.widget(find.byType(StationCallout));
      expect(card.station.id, '1');
      final Rect r = t.getRect(find.byType(StationCallout));
      expect(r.bottom, lessThan(t.getRect(preview).top));
      await snap(t, 'picked');
    });

    testWidgets('nothing could be loaded: says what to do', (t) async {
      await map(t, stations: const []);
      expect(preview, findsOneWidget);
      expect(
        inPreview('Check your connection and try again.').hitTestable(),
        findsOneWidget,
      );
      await snap(t, 'none');
    });

    for (final (Size size, double text) in [
      (const Size(320, 568), 1.0),
      (const Size(360, 640), 1.0),
      (const Size(360, 640), 2.0),
      (const Size(412, 915), 1.3),
      (const Size(800, 1200), 1.0),
      (const Size(844, 390), 1.0),
    ]) {
      testWidgets('fits $size, text x$text', (t) async {
        await map(t, size: size, text: text);
        await snap(t, 'fit-${size.width.round()}x${size.height.round()}-$text');
        expect(t.takeException(), isNull);
        expect(find.text('Chargers nearby').hitTestable(), findsOneWidget);
        if (size.height > 600 && text < 2) {
          expect(inPreview('Tata Power 1').hitTestable(), findsOneWidget);
          expect(drawer(t), lessThan(0.36));
        }
      });
    }
  });

  group('search hints', () {
    String shown(WidgetTester t) => t
        .widget<Text>(
          find
              .descendant(
                of: find.byType(SearchHints),
                matching: find.byType(Text),
              )
              .last,
        )
        .data!;

    late TextEditingController text;
    late FocusNode focus;
    setUp(() {
      text = TextEditingController();
      focus = FocusNode();
    });
    tearDown(() {
      text.dispose();
      focus.dispose();
    });

    Future<void> bar(
      WidgetTester t, {
      double width = 390,
      int notifs = 0,
      bool listening = false,
      double scale = 1,
      bool ticking = true,
    }) async {
      screen(t, Size(width, 700), text: scale);
      await t.pumpWidget(
        app(
          TickerMode(
            enabled: ticking,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 60, 16, 0),
              child: ChargeSearchBar(
                controller: text,
                focusNode: focus,
                data: _home(notifs: notifs),
                listening: listening,
                onChanged: (_) {},
                onVoice: () {},
                onClear: () {},
                onLogoTap: () {},
                onBell: () {},
                onProfile: () {},
              ),
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 100));
    }

    testWidgets('show one after the other and start over', (t) async {
      await bar(t);
      for (int i = 0; i <= kSearchHints.length; i++) {
        expect(shown(t), kSearchHints[i % kSearchHints.length]);
        expect(
          find.descendant(
            of: find.byType(SearchHints),
            matching: find.byType(Text),
          ),
          findsOneWidget,
        );
        await t.pump(Duration(milliseconds: i == 0 ? 3000 : 2350));
        await t.pump(const Duration(milliseconds: 50));
        if (i == 0) {
          // Halfway: the old hint is above the new one, not on top of it.
          await snap(t, 'hint-moving');
          expect(
            t.getCenter(find.text(kSearchHints[0])).dy,
            lessThan(t.getCenter(find.text(kSearchHints[1])).dy - 8),
          );
        }
        await t.pump(const Duration(milliseconds: 600));
      }
    });

    testWidgets('typing stops them, clearing brings them back', (t) async {
      await bar(t);
      await t.enterText(find.byType(TextField), 'Adyar');
      await t.pump(const Duration(seconds: 1));
      final String before = shown(t);
      await t.pump(SearchHints.every * 3);
      await t.pump(const Duration(seconds: 1));
      expect(shown(t), before);
      expect(text.text, 'Adyar');
      expect(focus.hasFocus, isTrue);

      text.clear();
      await t.pump();
      expect(shown(t), kSearchHints.first);
      await t.pump(SearchHints.every);
      await t.pump(const Duration(seconds: 1));
      expect(shown(t), kSearchHints[1]);
      expect(focus.hasFocus, isTrue);
    });

    testWidgets('voice search still says Listening', (t) async {
      await bar(t, listening: true);
      expect(find.text('Listening…'), findsOneWidget);
      expect(find.byType(SearchHints), findsNothing);
    });

    testWidgets('stand still while the map is not on screen', (t) async {
      await bar(t, ticking: false);
      await t.pump(SearchHints.every * 2);
      await t.pump(const Duration(seconds: 1));
      expect(shown(t), kSearchHints.first);
    });

    testWidgets('the bar keeps its size, whatever the hint', (t) async {
      for (final (double w, int notifs, double scale) in [
        (390.0, 0, 1.0),
        (390.0, 3, 1.0),
        (320.0, 3, 1.0),
        (360.0, 0, 2.0),
      ]) {
        await t.pumpWidget(const SizedBox());
        await bar(t, width: w, notifs: notifs, scale: scale);
        for (int i = 0; i < kSearchHints.length; i++) {
          expect(t.takeException(), isNull);
          expect(t.getSize(find.byType(ChargeSearchBar)).height, 56);
          // The whole hint is inside the text box, never cut off.
          final Rect box = t.getRect(find.byType(TextField));
          final Rect hint = t.getRect(find.text(kSearchHints[i]));
          expect(hint.right, lessThanOrEqualTo(box.right + 0.5));
          expect(hint.height, lessThanOrEqualTo(56));
          await t.pump(SearchHints.every);
          await t.pump(const Duration(seconds: 1));
        }
      }
    });

    testWidgets('a screen reader hears one steady label', (t) async {
      final SemanticsHandle h = t.ensureSemantics();
      await bar(t);
      expect(find.bySemanticsLabel(SearchHints.label), findsWidgets);
      expect(find.bySemanticsLabel(kSearchHints[2]), findsNothing);
      h.dispose();
    });

    testWidgets('on the real map: type, clear, hints again', (t) async {
      await map(t);
      await t.tap(find.byType(TextField));
      await t.enterText(find.byType(TextField), 'chargers near me');
      await run(t, 600);
      expect(find.text('Around you'), findsOneWidget); // the smart row
      await t.tap(find.bySemanticsLabel('Clear search'));
      await run(t, 300);
      expect(shown(t), kSearchHints.first);
    });
  });

  group('Host side', () {
    Future<int Function()> host(
      WidgetTester t, {
      Size size = const Size(390, 844),
      double text = 1,
    }) async {
      int went = 0;
      screen(t, size, text: text);
      await t.pumpWidget(
        Provider<EngagementRepository>.value(
          value: FakeEngagement(),
          child: app(
            HostTab(
              data: _home(notifs: 2),
              onAdd: () {},
              onEdit: (_) {},
              onShowOnMap: (_) {},
              onDetails: (_) {},
              onBell: () {},
              onProfile: () {},
              onMap: () => went++,
            ),
          ),
        ),
      );
      await run(t, 1000);
      return () => went;
    }

    testWidgets('"Go to map" in words opens the map', (t) async {
      final int Function() went = await host(t);
      await snap(t, 'host');
      await t.tap(find.text('Go to map'));
      expect(went(), 1);
    });

    for (final (Size size, double text) in [
      (const Size(320, 568), 1.0),
      (const Size(360, 640), 2.0),
    ]) {
      testWidgets('it fits $size, text x$text', (t) async {
        await host(t, size: size, text: text);
        await snap(t, 'host-${size.width.round()}-$text');
        expect(t.takeException(), isNull);
        expect(find.text('Go to map').hitTestable(), findsOneWidget);
      });
    }
  });
}
