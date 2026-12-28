import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/features/charge/charge_drawer.dart';
import 'package:powerbunkhost/features/charge/charge_sheet.dart';
import 'package:powerbunkhost/features/charge/route_cards.dart';
import 'package:powerbunkhost/features/charge/trip_logic.dart';
import 'package:powerbunkhost/services/routes_service.dart';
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

  for (final double scale in [1, 1.3, 2]) {
    testWidgets('route cards fit and can be picked, text x$scale', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      int picked = 0;
      Future<void> show({required bool cards}) => t.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => ChargeDrawer(
                controller: ctl,
                extent: extent,
                barBottom: 100,
                extra: cards ? RouteCards.height(context) : 0,
                peek: ChargeSheetPeek(
                  subtitle: '',
                  eta: const TripEta('Arrive Tue 10:52 AM', '1250 km'),
                  onStart: () {},
                  routes: cards
                      ? RouteCards(
                          routes: const [
                            RouteResult([], 52000, 21600, [], 'Coast Road'),
                            RouteResult(
                              [],
                              55000,
                              85000,
                              [],
                              'Rajiv Gandhi Salai and more',
                            ),
                            RouteResult([], 68000, 90000),
                          ],
                          chargers: const [0, 124, 1],
                          picked: picked,
                          onPick: (i) => picked = i,
                        )
                      : null,
                ),
                builder: (sc) => ListView(controller: sc),
              ),
            ),
          ),
        ),
      );
      await show(cards: false);
      await t.pumpAndSettle();
      final double before = ctl.size;
      await show(cards: true);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      // The closed drawer grew, and is still closed.
      expect(ctl.size, greaterThan(before + 0.1));
      expect(ctl.size, lessThan(0.6));

      await t.tap(find.text('124 chargers'));
      await t.pumpAndSettle();
      expect(picked, 1);
      expect(ctl.size, lessThan(0.6), reason: 'a pick must not open it');

      // Back to one route: it shrinks again.
      await show(cards: false);
      await t.pumpAndSettle();
      expect(ctl.size, closeTo(before, 0.001));
    });
  }

  test('one logo size', () => expect(PbWordmark.barHeight, 26));
}
