import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:powerbunkhost/screens/street_view_screen.dart';
import 'package:powerbunkhost/widgets/map_controls.dart';
import 'package:powerbunkhost/widgets/street_view_panorama.dart';

void main() {
  const LatLng chennai = LatLng(13.0827, 80.2707);

  group('Street View screen', () {
    late ValueChanged<bool> answer;
    late int loads;

    Future<void> open(WidgetTester t) async {
      loads = 0;
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => StreetViewScreen(
                    title: 'Zeon Charging, Adyar',
                    position: chennai,
                    panorama: (onResult) {
                      answer = onResult;
                      return _Photo(onLoad: () => loads++);
                    },
                  ),
                ),
              ),
              child: const Text('map'),
            ),
          ),
        ),
      );
      await t.tap(find.text('map'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
    }

    testWidgets('waits, then shows the photo; back returns to the map', (
      t,
    ) async {
      await open(t);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      answer(true);
      await t.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('photo'), findsOneWidget);
      expect(find.text('Zeon Charging, Adyar'), findsOneWidget);
      expect(loads, 1); // one view = one charge

      // Neither a late "not found" nor the timeout takes the photo away.
      answer(false);
      await t.pump(StreetViewScreen.patience);
      expect(find.text('photo'), findsOneWidget);

      await t.tap(find.bySemanticsLabel('Back'));
      await t.pumpAndSettle();
      expect(find.text('map'), findsOneWidget);
    });

    testWidgets('no photos: says so, and can try again or go back', (t) async {
      await open(t);
      answer(false);
      await t.pump();
      expect(find.text('No street photos here'), findsOneWidget);
      expect(find.text('photo'), findsNothing);

      await t.tap(find.text('Try again'));
      await t.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(loads, 2);

      answer(false);
      await t.pump();
      await t.tap(find.text('Back to map'));
      await t.pumpAndSettle();
      expect(find.text('map'), findsOneWidget);
    });

    testWidgets('no answer at all: stops waiting', (t) async {
      await open(t);
      await t.pump(StreetViewScreen.patience);
      expect(find.text('No street photos here'), findsOneWidget);
    });
  });

  testWidgets('the native view gets the position and its answer comes back', (
    t,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final TestDefaultBinaryMessenger messenger = t.binding.defaultBinaryMessenger;
    Map<dynamic, dynamic>? created;
    final List<String> calls = [];
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (c) async {
      if (c.method == 'create') {
        created = c.arguments as Map<dynamic, dynamic>;
        final MethodChannel ch = MethodChannel(
          '${StreetViewPanorama.viewType}_${created!['id']}',
        );
        messenger.setMockMethodCallHandler(ch, (c) async {
          calls.add(c.method);
          return null;
        });
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        SystemChannels.platform_views,
        null,
      ),
    );

    bool? result;
    await t.pumpWidget(
      MaterialApp(
        home: StreetViewPanorama(
          position: chennai,
          onResult: (v) => result = v,
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(created!['viewType'], 'powerbunk/street_view');
    expect(
      const StandardMessageCodec().decodeMessage(
        ByteData.sublistView(created!['params'] as Uint8List),
      ),
      {'lat': 13.0827, 'lng': 80.2707},
    );
    expect(calls, ['start']);

    await messenger.handlePlatformMessage(
      '${StreetViewPanorama.viewType}_${created!['id']}',
      const StandardMethodCodec().encodeMethodCall(const MethodCall('found')),
      (_) {},
    );
    expect(result, isTrue);
    debugDefaultTargetPlatformOverride = null;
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

/// Stands in for the native view and counts how often it is built anew.
class _Photo extends StatefulWidget {
  const _Photo({required this.onLoad});

  final VoidCallback onLoad;

  @override
  State<_Photo> createState() => _PhotoState();
}

class _PhotoState extends State<_Photo> {
  @override
  void initState() {
    super.initState();
    widget.onLoad();
  }

  @override
  Widget build(BuildContext context) => const Text('photo');
}
