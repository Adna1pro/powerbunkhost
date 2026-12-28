import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:powerbunkhost/features/charge/charge_models.dart';
import 'package:powerbunkhost/features/charge/trip_logic.dart';
import 'package:powerbunkhost/features/charge/trip_panel.dart';
import 'package:powerbunkhost/services/routes_service.dart';

void main() {
  group('travel time and arrival', () {
    test('same day', () {
      final TripEta e = TripEta.of(
        const RouteResult([], 12000, 32 * 60),
        DateTime(2026, 12, 28, 18, 8),
      );
      expect(e.title, '32 min');
      expect(e.detail, 'Arrive 6:40 PM · 12 km');
    });

    test('past midnight names the day', () {
      final TripEta e = TripEta.of(
        const RouteResult([], 300000, 5 * 3600),
        DateTime(2026, 12, 28, 20),
      );
      expect(e.title, '5 h');
      expect(e.detail, 'Arrive Tue 1:00 AM · 300 km');
    });
  });

  group('trip order', () {
    TripPoint p(String n) => TripPoint(n, const LatLng(13, 80), stationId: n);
    List<String> names(List<TripPoint> l) => [for (final x in l) x.label];

    test('moving a point can change the start or the destination', () {
      final List<TripPoint> t = [const TripPoint.me(), p('A'), p('B')];
      expect(names(moveTripPoint(t, 2, 1)), ['Your location', 'B', 'A']);
      expect(names(moveTripPoint(t, 0, 2)), ['A', 'B', 'Your location']);
      expect(names(t), ['Your location', 'A', 'B']);
    });

    test('a new stop keeps the order the driver dragged', () {
      const Map<String, double> km = {'A': 1, 'B': 5, 'C': 3};
      double rank(TripPoint x) => km[x.label] ?? double.infinity;
      expect(names(insertStop([p('A'), p('B')], p('C'), rank)), [
        'A',
        'C',
        'B',
      ]);
      expect(names(insertStop([p('B'), p('A')], p('C'), rank)), [
        'C',
        'B',
        'A',
      ]);
      expect(names(insertStop([p('A')], p('X'), rank)), ['A', 'X']);
    });
  });

  group('home view', () {
    test('5 km in a city', () {
      expect(homeRadiusKm([0.2, 0.5, 0.9, 1.1, 1.4, 8]), 5);
    });
    test('further when chargers are far apart', () {
      expect(homeRadiusKm([3, 9, 14, 18, 20, 90]), closeTo(22, 0.01));
      expect(homeRadiusKm([40]), closeTo(44, 0.01));
    });
    test('never a broken map', () {
      expect(homeRadiusKm([]), 5);
      expect(homeRadiusKm([13000]), 1000);
    });
  });

  group('trip panel', () {
    late List<(int, int)> moves;
    late int taps;

    Future<void> show(
      WidgetTester t,
      List<({String name, String? time})> stops,
    ) async {
      moves = [];
      taps = 0;
      t.view.physicalSize = const Size(360, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                TripPanel(
                  from: 'Your location',
                  to: 'Phoenix Marketcity',
                  stops: stops,
                  onBack: () {},
                  onEditFrom: () => taps++,
                  onEditTo: () => taps++,
                  onEditStop: (_) => taps++,
                  onRemoveStop: (_) => taps++,
                  onSwap: () => taps++,
                  onMove: (a, b) => moves.add((a, b)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    testWidgets('drag the destination above the stop', (t) async {
      await show(t, [(name: 'Tata Power Guindy, Chennai', time: '18 min')]);
      final Finder handles = find.byIcon(LucideIcons.equal300);
      expect(handles, findsNWidgets(3));
      expect(find.text('18 min'), findsOneWidget);
      await t.timedDrag(
        handles.last,
        const Offset(0, -50),
        const Duration(milliseconds: 400),
      );
      await t.pumpAndSettle();
      expect(moves, [(2, 1)]);
      expect(taps, 0);
    });

    testWidgets('drag the start to the end', (t) async {
      await show(t, [(name: 'Tata Power Guindy, Chennai', time: '18 min')]);
      await t.timedDrag(
        find.byIcon(LucideIcons.equal300).first,
        const Offset(0, 110),
        const Duration(milliseconds: 400),
      );
      await t.pumpAndSettle();
      expect(moves, [(0, 2)]);
    });

    testWidgets('long press drags the whole row, a tap edits it', (t) async {
      await show(t, []);
      final TestGesture g = await t.startGesture(
        t.getCenter(find.text('Phoenix Marketcity')),
      );
      await t.pump(const Duration(milliseconds: 700));
      await g.moveBy(const Offset(0, -25));
      await t.pump();
      await g.moveBy(const Offset(0, -25));
      await t.pump(const Duration(milliseconds: 300));
      await g.up();
      await t.pumpAndSettle();
      expect(moves, [(1, 0)]);
      expect(taps, 0);

      await t.tap(find.text('Phoenix Marketcity'));
      await t.pumpAndSettle();
      expect(taps, 1);
    });
  });
}
