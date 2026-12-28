import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/features/charge/charge_drawer.dart';
import 'package:powerbunkhost/features/charge/charge_sheet.dart';
import 'package:powerbunkhost/features/charge/trip_logic.dart';
import 'package:powerbunkhost/widgets/pb_wordmark.dart';

/// The Charge tab's drawer is either closed (the map) or full screen.
void main() {
  late DraggableScrollableController ctl;
  late ValueNotifier<double> extent;

  Future<void> open(WidgetTester t, {double height = 800}) async {
    t.view.physicalSize = Size(390, height);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChargeDrawer(
            controller: ctl,
            extent: extent,
            barBottom: 100,
            peek: const Text('Chargers nearby'),
            builder: (sc) => ListView(
              controller: sc,
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                for (int i = 0; i < 30; i++)
                  SizedBox(height: 80, child: Text('row $i')),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  setUp(() {
    ctl = DraggableScrollableController();
    extent = ValueNotifier<double>(0.1);
  });

  const double closed = 80 / 800; // 24 handle + 56 bar

  testWidgets('starts closed, with a bar to open it', (t) async {
    await open(t);
    expect(ctl.size, closeTo(closed, 0.001));
    expect(extent.value, closeTo(closed, 0.001));
    expect(t.getTopLeft(find.text('Chargers nearby')).dy, greaterThan(720));
  });

  testWidgets('a tap opens it full screen, "Map" closes it', (t) async {
    await open(t);
    await t.tap(find.text('Chargers nearby'));
    await t.pumpAndSettle();
    expect(ctl.size, 1);
    // The list starts below the search bar.
    expect(t.getTopLeft(find.text('row 0')).dy, greaterThan(100));

    await t.tap(find.text('Map'));
    await t.pumpAndSettle();
    expect(ctl.size, closeTo(closed, 0.001));
  });

  testWidgets('never rests in between', (t) async {
    await open(t);
    for (final double pull in [60.0, 200.0, 300.0, 420.0, 600.0]) {
      ctl.jumpTo(closed);
      await t.pumpAndSettle();
      // Slow, so only the distance decides.
      await t.timedDragFrom(
        const Offset(195, 760),
        Offset(0, -pull),
        const Duration(seconds: 3),
      );
      await t.pumpAndSettle();
      expect(
        ctl.size == 1 || (ctl.size - closed).abs() < 0.001,
        isTrue,
        reason: 'pulled $pull, stopped at ${ctl.size}',
      );
    }
  });

  testWidgets('a short flick up opens it, pulling the list down closes it', (
    t,
  ) async {
    await open(t);
    await t.flingFrom(const Offset(195, 760), const Offset(0, -80), 900);
    await t.pumpAndSettle();
    expect(ctl.size, 1);

    await t.flingFrom(const Offset(195, 300), const Offset(0, 250), 1200);
    await t.pumpAndSettle();
    expect(ctl.size, closeTo(closed, 0.001));
  });

  testWidgets('scrolling the open list keeps it open', (t) async {
    await open(t);
    ctl.jumpTo(1);
    await t.pumpAndSettle();
    await t.dragFrom(const Offset(195, 500), const Offset(0, -300));
    await t.pumpAndSettle();
    expect(ctl.size, 1);
    expect(find.text('row 0').hitTestable(), findsNothing);
  });

  testWidgets('stays closed when the screen gets shorter', (t) async {
    await open(t);
    await open(t, height: 500);
    expect(ctl.size, closeTo(80 / 500, 0.001));
  });

  for (final double scale in [1, 1.3, 2]) {
    for (final bool trip in [false, true]) {
      testWidgets('closed bar fits, text x$scale, trip: $trip', (t) async {
        t.view.physicalSize = const Size(320, 640);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: ChargeDrawer(
                controller: ctl,
                extent: extent,
                barBottom: 100,
                peek: ChargeSheetPeek(
                  subtitle: '20 in view',
                  eta: trip
                      ? const TripEta(
                          '5 h 32 min',
                          'Arrive Tue 6:40 PM · 312 km',
                        )
                      : null,
                  onStart: () {},
                ),
                builder: (sc) => ListView(controller: sc),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }
  }

  test('one logo size', () => expect(PbWordmark.barHeight, 26));
}
