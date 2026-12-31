import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/core/theme.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/models/home_data.dart';
import 'package:powerbunkhost/models/station.dart';
import 'package:powerbunkhost/models/vehicle.dart';
import 'package:powerbunkhost/screens/host_tab.dart';
import 'package:powerbunkhost/screens/request_screens.dart';
import 'package:powerbunkhost/services/charger_repository.dart';
import 'package:powerbunkhost/services/request_repository.dart';
import 'package:powerbunkhost/services/vehicle_repository.dart';
import 'package:powerbunkhost/widgets/host_requests.dart';
import 'package:powerbunkhost/widgets/manage_charger_sheet.dart';
import 'package:powerbunkhost/widgets/pb_header.dart';
import 'package:provider/provider.dart';

import 'support/fake_services.dart';

/// Things found while looking at every screen before the first release.

class _Requests extends FakeNothing implements RequestRepository {
  _Requests({this.list, this.one});

  /// One answer for each time the screen asks.
  final List<Stream<List<ChargeRequest>>>? list;
  final Stream<ChargeRequest?>? one;

  @override
  Stream<List<ChargeRequest>> watchMine() => list!.removeAt(0);
  @override
  Stream<ChargeRequest?> watchOne(String id) => one!;
}

class _Vehicles extends FakeNothing implements VehicleRepository {
  @override
  Stream<List<Vehicle>> watch() => Stream.value(const []);
}

class _Chargers extends FakeNothing implements ChargerRepository {
  _Chargers({this.fails = false});
  final bool fails;
  final List<int> saved = [];

  @override
  Future<Map<String, dynamic>> loadDetails(String uid, String id) async => {
    'chargers': [
      {'cat': 'acWallbox', 'price': 14, 'guns': <Object>[]},
    ],
  };
  @override
  Future<void> setPrice(String uid, String id, int price) async {
    if (fails) throw Exception('offline');
    saved.add(price);
  }
}

const Charger _charger = Charger(
  id: 'a',
  kind: ChargerKind.acCharger,
  property: 'individual',
  lat: 13,
  lng: 80,
  addressTitle: '4th Main Road',
  addressSubtitle: 'Velachery, Chennai',
  locality: 'Velachery',
  status: Charger.approved,
  detailsVersion: 2,
  live: true,
);

const ChargeRequest _request = ChargeRequest(
  id: '1',
  status: RequestStatus.pending,
  driverUid: 'd',
  driverName: 'Karthik Subramanian',
  driverPhone: '',
  hostUid: 'h',
  chargerId: 'a',
  chargerName: "Asha's AC Charger",
  lat: 13,
  lng: 80,
  vehicle: 'Tata Nexon EV',
  plugs: ['CCS2'],
  etaMin: 15,
  note: '',
);

void main() {
  setUpAll(() async {
    final FontLoader font = FontLoader('PlusJakartaSans');
    for (final String w in ['Regular', 'Medium', 'SemiBold']) {
      final File f = File('assets/fonts/PlusJakartaSans-$w.ttf');
      font.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await font.load();
  });

  Future<void> show(
    WidgetTester t,
    Widget body, {
    RequestRepository? requests,
    Size size = const Size(390, 844),
    double text = 1,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      MultiProvider(
        providers: [
          Provider<RequestRepository>.value(value: requests ?? FakeRequests()),
          Provider<VehicleRepository>.value(value: _Vehicles()),
        ],
        child: MaterialApp(theme: buildPbTheme(), home: body),
      ),
    );
    await t.pump(const Duration(milliseconds: 600));
  }

  /// The words are all there: not cut by an ellipsis or by their box.
  void whole(WidgetTester t, String words) {
    final Finder f = find.text(words);
    expect(
      t
          .renderObject<RenderParagraph>(
            find.descendant(of: f, matching: find.byType(RichText)),
          )
          .didExceedMaxLines,
      isFalse,
    );
  }

  testWidgets('requests that fail to load can be tried again', (t) async {
    await show(
      t,
      const MyRequestsScreen(),
      requests: _Requests(
        list: [Stream.error(Exception('offline')), Stream.value(const [])],
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await t.tap(find.text('Try again'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Find a charger'), findsOneWidget);
  });

  testWidgets('one request: failed, gone, or still loading', (t) async {
    await show(
      t,
      const RequestStatusScreen(requestId: '1'),
      requests: _Requests(one: Stream.error(Exception('offline'))),
    );
    expect(find.text('Try again'), findsOneWidget);

    await t.pumpWidget(const SizedBox());
    await show(
      t,
      const RequestStatusScreen(requestId: '1'),
      requests: _Requests(one: Stream.value(null)),
    );
    expect(find.text('This request is no longer here.'), findsOneWidget);

    await t.pumpWidget(const SizedBox());
    final StreamController<ChargeRequest?> wait = StreamController();
    addTearDown(wait.close);
    await show(
      t,
      const RequestStatusScreen(requestId: '1'),
      requests: _Requests(one: wait.stream),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('the arrival choices sit side by side', (t) async {
    await show(
      t,
      RequestChargeScreen(
        charger: Station(
          id: 'h',
          name: "Asha's home charger",
          address: 'Velachery',
          lat: 13,
          lng: 80,
          connectors: const ['Type 2'],
          ports: 1,
          kwPerPort: const [7],
          kwMax: 7,
          operator: 'Powerbunk',
          source: 'powerbunk',
          otherNames: const [],
          hostUid: 'asha',
          accepting: true,
        ),
      ),
    );
    expect(
      t.getCenter(find.text('Now')).dy,
      t.getCenter(find.text('15 min')).dy,
    );
  });

  group('the price in Manage charger', () {
    Future<void> change(WidgetTester t, _Chargers repo) async {
      await show(
        t,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => ManageChargerSheet(
                  charger: _charger,
                  name: 'My charger',
                  repo: repo,
                  uid: 'me',
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.add_circle_outline));
      await t.pump();
      await t.tap(find.text('Done'));
      await t.pumpAndSettle();
    }

    testWidgets('Done saves it', (t) async {
      final _Chargers repo = _Chargers();
      await change(t, repo);
      expect(repo.saved, [15]);
      expect(find.text('Manage charger'), findsNothing);
    });

    testWidgets('not saved: the sheet stays and says so', (t) async {
      await change(t, _Chargers(fails: true));
      expect(find.text('Manage charger'), findsOneWidget);
      expect(find.textContaining("Couldn't save"), findsOneWidget);
    });
  });

  testWidgets('chargers that fail to load can be tried again', (t) async {
    int tries = 0;
    await show(
      t,
      Scaffold(
        body: HostTab(
          data: const HomeData(
            chargers: [],
            loading: false,
            hasError: true,
            firstName: 'Asha',
            profileIncomplete: false,
            notifCount: 0,
          ),
          onAdd: () {},
          onEdit: (_) {},
          onShowOnMap: (_) {},
          onDetails: (_) {},
          onBell: () {},
          onProfile: () {},
          onRetry: () => tries++,
        ),
      ),
    );
    await t.tap(find.text('Try again'));
    expect(tries, 1);
  });

  testWidgets('a long name fits in the new request popup', (t) async {
    await show(t, const Scaffold(body: SizedBox.expand()));
    unawaited(
      showNewRequestDialog(t.element(find.byType(SizedBox).first), _request),
    );
    await t.pumpAndSettle();
    whole(t, 'Karthik Subramanian wants to charge');
    expect(find.text('In 15 min'), findsOneWidget);
  });

  testWidgets('a page title is never cut off with large text', (t) async {
    await show(
      t,
      Scaffold(
        body: PbHeader(onBack: () {}, center: const Text('Charging requests')),
      ),
      size: const Size(320, 568),
      text: 2,
    );
    // On one line: a second line falls outside the bar.
    final RenderParagraph title = t.renderObject(
      find.descendant(
        of: find.text('Charging requests'),
        matching: find.byType(RichText),
      ),
    );
    expect(
      title.size.width,
      closeTo(title.getMaxIntrinsicWidth(double.infinity), 1),
    );
  });
}
