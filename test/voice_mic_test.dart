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
import 'package:powerbunkhost/features/charge/trip_panel.dart';
import 'package:powerbunkhost/features/tour/tour_store.dart';
import 'package:powerbunkhost/features/voice/voice_card.dart';
import 'package:powerbunkhost/features/voice/voice_command.dart';
import 'package:powerbunkhost/features/voice/voice_link.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/models/home_data.dart';
import 'package:powerbunkhost/models/saved_charger.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/screens/charge_tab.dart';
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
import 'package:speech_to_text_platform_interface/speech_to_text_platform_interface.dart';

import 'support/fake_map.dart';

/// Pictures to look at: SHOTS=folder flutter test test/voice_mic_test.dart
final String? _shots = Platform.environment['SHOTS'];

class _Nothing {
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class _Engagement extends _Nothing implements EngagementRepository {
  @override
  Future<void> log(Station s, String kind) async {}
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
  @override
  Future<List<Station>?> area(double lat, double lng, double km) async => null;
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
  @override
  Stream<List<Station>> watch() => const Stream.empty();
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
  @override
  Future<bool> isLocationServiceEnabled() async => true;
  @override
  Future<LocationPermission> checkPermission() async =>
      LocationPermission.whileInUse;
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

/// The phone's speech service.
class _Speech extends SpeechToTextPlatform with MockPlatformInterfaceMixin {
  bool on = false;
  @override
  Future<bool> initialize({
    dynamic debugLogging = false,
    List<SpeechConfigOption>? options,
  }) async => true;
  @override
  Future<List<dynamic>> locales() async => ['en_IN:English (India)'];
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<bool> listen({
    String? localeId,
    dynamic partialResults = true,
    dynamic onDevice = false,
    int listenMode = 0,
    dynamic sampleRate = 0,
    SpeechListenOptions? options,
  }) async {
    on = true;
    onStatus?.call('listening');
    return true;
  }

  @override
  Future<void> stop() async => on = false;
  @override
  Future<void> cancel() async => on = false;

  void hear(String words, {bool last = true}) => onTextRecognition!(
    jsonEncode({
      'alternates': [
        {'recognizedWords': words, 'confidence': 0.9},
      ],
      'resultType': last ? 2 : 0,
    }),
  );
}

Station _station(
  String id,
  double lat,
  double lng, {
  List<String> plugs = const ['Type 2'],
  double kw = 7,
  bool? open,
}) => Station(
  id: id,
  name: 'Tata Power $id',
  address: '4th Main Road, Velachery',
  lat: lat,
  lng: lng,
  connectors: plugs,
  ports: 2,
  kwPerPort: [kw, kw],
  kwMax: kw,
  operator: 'Tata Power',
  source: 'ocm',
  otherNames: const [],
  openNow: open,
);

void main() {
  final GlobalKey shot = GlobalKey();
  late FakeMap map;
  late _Speech speech;
  late List<VoiceAction> handed;
  late List<String> asked;
  bool fromIcon = false;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('hemanthraj/flutter_compass'),
      (_) async => null,
    );
    messenger.setMockMethodCallHandler(VoiceLink.channel, (_) async {
      final bool was = fromIcon;
      fromIcon = false;
      return was;
    });
    final FontLoader font = FontLoader('PlusJakartaSans');
    for (final w in ['Regular', 'Medium', 'SemiBold']) {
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
    SpeechToTextPlatform.instance = speech = _Speech();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({TourSet.driver.key: true});
    GoogleMapsFlutterPlatform.instance = map = FakeMap();
    GeolocatorPlatform.instance = _Gps();
    handed = [];
    asked = [];
    fromIcon = false;
    speech.on = false;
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

  Future<void> open(WidgetTester t, {double text = 1}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    t.view.padding = const FakeViewPadding(top: 36, bottom: 16);
    t.view.viewPadding = const FakeViewPadding(top: 36, bottom: 16);
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final _Index index = _Index()
      ..addArea([
        _station('slow', 13.004, 80.204),
        _station('shut', 13.008, 80.204, plugs: ['CCS2'], kw: 60, open: false),
        _station('fast', 13.012, 80.193, plugs: ['CCS2'], kw: 60),
        _station('far', 12.95, 80.15, plugs: ['CCS2'], kw: 60),
      ]);
    addTearDown(index.dispose);
    await t.pumpWidget(
      MultiProvider(
        providers: [
          Provider<StationIndex>.value(value: index),
          Provider<SavedRepository>.value(value: _Saved()),
          Provider<ReportRepository>.value(value: _Reports()),
          Provider<OcmService>.value(value: _Ocm()),
          Provider<GoogleEvService>.value(value: _Google()),
          Provider<EngagementRepository>.value(value: _Engagement()),
          Provider<UserRepository>.value(value: _Users()),
          Provider<RequestRepository>.value(value: _Requests()),
          Provider<VehicleRepository>.value(value: _Vehicles()),
          Provider<PublicChargerRepository>.value(value: _Public()),
        ],
        child: RepaintBoundary(
          key: shot,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildPbTheme(),
            home: Scaffold(
              backgroundColor: PbColors.cream,
              body: ChargeTab(
                data: const HomeData(
                  chargers: [],
                  loading: false,
                  hasError: false,
                  firstName: 'Asha',
                  profileIncomplete: false,
                  notifCount: 0,
                ),
                focus: ValueNotifier<String?>(null),
                onAdd: () => handed.add(VoiceAction.addCharger),
                onEdit: (_) {},
                onBell: () => handed.add(VoiceAction.notifications),
                onProfile: () => handed.add(VoiceAction.profile),
                onVoice: handed.add,
              ),
            ),
          ),
        ),
      ),
    );
    await run(t, 2000);
  }

  Future<void> say(WidgetTester t, String words) async {
    final Finder mic = find.bySemanticsLabel('Voice search');
    await t.tap(
      mic.evaluate().isNotEmpty
          ? mic
          : find.bySemanticsLabel('Voice commands'),
    );
    await run(t, 300);
    expect(find.byType(VoiceCard), findsOneWidget);
    speech.hear(words.split(' ').first, last: false);
    await run(t, 100);
    speech.hear(words);
    await run(t, 1500);
    expect(find.byType(VoiceCard), findsNothing);
  }

  /// Google finds every place asked for; routes fail.
  Future<T> online<T>(Future<T> Function() body) => http.runWithClient(
    body,
    () => MockClient((r) async {
      if (!r.url.path.endsWith(':searchText')) return http.Response('{}', 500);
      final String q = (jsonDecode(r.body) as Map)['textQuery'] as String;
      asked.add(q);
      return http.Response(
        jsonEncode({
          'places': [
            {
              'id': q,
              'displayName': {'text': q},
              'formattedAddress': q,
              'location': {'latitude': 12.97, 'longitude': 77.59},
            },
          ],
        }),
        200,
      );
    }),
  );

  testWidgets('listening card: examples, then the words', (t) async {
    await open(t);
    await t.tap(find.bySemanticsLabel('Voice search'));
    await run(t, 400);
    expect(find.text('“Chargers on my way to Bangalore”'), findsOneWidget);
    await snap(t, 'voice-light');
    speech.hear('Take me to the', last: false);
    await run(t, 200);
    expect(
      find.descendant(
        of: find.byType(VoiceCard),
        matching: find.text('Take me to the'),
      ),
      findsOneWidget,
    );
    await snap(t, 'voice-heard');
    await t.tap(find.byTooltip('Stop listening'));
    await run(t, 300);
    expect(speech.on, isFalse);
  });

  testWidgets('dark, large text', (t) async {
    PbPalette.isDark = true;
    await open(t, text: 1.6);
    await t.tap(find.bySemanticsLabel('Voice search'));
    await run(t, 400);
    await snap(t, 'voice-dark-large');
    expect(t.takeException(), isNull);
  });

  testWidgets('nearest fast charger: skips slow and closed ones', (t) async {
    await online(() async {
      await open(t);
      await say(t, 'Take me to the nearest fast charger');
      expect(t.widget<TripPanel>(find.byType(TripPanel)).to, 'Tata Power fast');
      await snap(t, 'voice-trip');
    });
  });

  testWidgets('a whole trip by voice', (t) async {
    await online(() async {
      await open(t);
      await say(t, 'Give me chargers on my way to Bangalore in Powerbunk');
      TripPanel panel() => t.widget<TripPanel>(find.byType(TripPanel));
      expect(asked, ['Bangalore']);
      expect(panel().to, 'Bangalore');

      await say(t, 'Add a stop at Vellore');
      expect(asked.last, 'vellore');
      expect(panel().stops.length, 1);

      // Only filters: the trip stays, and its list opens.
      await say(t, 'only fast chargers');
      expect(find.byType(TripPanel), findsOneWidget);
      await t.binding.handlePopRoute(); // back to the map, where the mic is
      await run(t, 900);

      await say(t, 'swap the route');
      expect(panel().from, 'Bangalore');
      await say(t, 'End the trip');
      expect(find.byType(TripPanel), findsNothing);
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    });
  });

  testWidgets('commands that need something say what', (t) async {
    await open(t);
    await say(t, 'start navigation');
    expect(find.textContaining('Start a trip first'), findsOneWidget);
    await say(t, 'save this charger');
    expect(find.textContaining('Tap a charger on the map'), findsOneWidget);
  });

  testWidgets('map and app commands', (t) async {
    await open(t);
    await say(t, 'stop accepting requests');
    await say(t, 'open my profile');
    await say(t, 'dark mode');
    await say(t, 'list my charger');
    expect(handed, [
      VoiceAction.stopAccepting,
      VoiceAction.profile,
      VoiceAction.darkMode,
      VoiceAction.addCharger,
    ]);
    expect(asked, isEmpty); // Google never sees a command
  });

  testWidgets('silence gets an answer, with examples to tap', (t) async {
    await open(t);
    await t.tap(find.bySemanticsLabel('Voice search'));
    await run(t, 300);
    speech.onError!(
      jsonEncode({'errorMsg': 'error_no_match', 'permanent': true}),
    );
    await run(t, 900);
    expect(find.text("I didn't catch that."), findsOneWidget);
    await t.tap(find.text('Examples'));
    await run(t, 900);
    expect(find.text('What you can say'), findsOneWidget);
    await snap(t, 'voice-help');
    await t.tap(find.text('“Cheapest charger open now”'));
    await run(t, 900);
    expect(find.text('What you can say'), findsNothing);
  });

  testWidgets('"Voice search" on the app icon listens at once', (t) async {
    fromIcon = true;
    await open(t);
    expect(handed, [VoiceAction.map]); // even when the app starts on Host
    expect(find.byType(VoiceCard), findsOneWidget);
    expect(speech.on, isTrue);
  });

  testWidgets('a normal start does not listen', (t) async {
    await open(t);
    expect(speech.on, isFalse);
    expect(map.moves, isNotEmpty);
  });
}
