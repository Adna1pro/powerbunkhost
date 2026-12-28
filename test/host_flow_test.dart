import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/core/theme.dart';
import 'package:powerbunkhost/models/charger.dart';
import 'package:powerbunkhost/models/charger_change.dart';
import 'package:powerbunkhost/models/home_data.dart';
import 'package:powerbunkhost/p2/features/phase2/data/repositories.dart';
import 'package:powerbunkhost/p2/features/phase2/models/gun.dart';
import 'package:powerbunkhost/p2/features/phase2/models/models.dart' as p2;
import 'package:powerbunkhost/p2/features/phase2/state/gun_actions.dart';
import 'package:powerbunkhost/p2/features/phase2/state/registration_controller.dart';
import 'package:powerbunkhost/p2/phase1_bridge.dart';
import 'package:powerbunkhost/p2/phase2_host.dart';
import 'package:powerbunkhost/screens/host_tab.dart';
import 'package:powerbunkhost/screens/profile_screen.dart';
import 'package:powerbunkhost/services/engagement_repository.dart';
import 'package:powerbunkhost/state/onboarding_state.dart';
import 'package:powerbunkhost/widgets/change_charger_sheet.dart';
import 'package:powerbunkhost/widgets/charger_card.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';
import 'package:provider/provider.dart';

class _Engagement implements EngagementRepository {
  @override
  Future<Map<String, int>> totals(List<String> ids) async => {};

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Only the side the app shows; the real one needs Firebase.
class _Side extends ChangeNotifier implements OnboardingState {
  @override
  HomeTab tab = HomeTab.charge;

  @override
  void switchTo(HomeTab t) {
    tab = t;
    notifyListeners();
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Keeps Phase 2's answers in memory.
class _Answers implements RegistrationRepository {
  _Answers([this.saved]);

  p2.Registration? saved;

  @override
  Future<p2.Registration?> load() async => saved;

  @override
  Future<void> save(p2.Registration r) async => saved = r;
}

const ChargerBasics _home = ChargerBasics(
  kind: ChargerKind.homeSocket,
  property: 'individual',
  lat: 13,
  lng: 80,
  addressTitle: '4th Main Road',
  addressSubtitle: 'Velachery, Chennai',
  locality: 'Velachery',
);

Charger _charger(
  String id, {
  ChargerKind kind = ChargerKind.acCharger,
  String status = Charger.approved,
  int version = 2,
  bool live = false,
  ChargerBasics? change,
}) => Charger(
  id: id,
  kind: kind,
  property: 'individual',
  lat: 13,
  lng: 80,
  addressTitle: '4th Main Road',
  addressSubtitle: 'Velachery, Chennai',
  locality: 'Velachery',
  status: status,
  detailsVersion: version,
  live: live,
  pendingChange: change,
);

const p2.Photo _photo = p2.Photo(path: 'x.jpg', state: p2.PhotoState.ok);

p2.Registration _filled({
  String name = 'Green Leaf Cafe',
  p2.RegStatus status = p2.RegStatus.corrections,
}) => p2.Registration(
  name: name,
  vehicles: const {'4w'},
  parking: const [_photo],
  common: const p2.Availability(mode: p2.AvMode.set, days: {0, 1}),
  status: status,
  chargers: const [
    p2.Charger(
      id: 'c1',
      p1: p2.Phase1Charger.wallbox,
      cat: p2.ChargerCat.acWallbox,
      conn: ['type2'],
      photos: [_photo],
      price: 13,
      serial: 'PB12345',
      guns: [Gun(id: 'A', connector: 'type2')],
    ),
  ],
);

void main() {
  // The real font: the test font is twice as wide.
  setUpAll(() async {
    final FontLoader font = FontLoader('PlusJakartaSans');
    for (final String w in ['Regular', 'Medium', 'SemiBold']) {
      final bytes = File('assets/fonts/PlusJakartaSans-$w.ttf');
      font.addFont(
        Future.value(ByteData.sublistView(bytes.readAsBytesSync())),
      );
    }
    await font.load();
  });

  group('changing a charger', () {
    final Map<String, dynamic> old = _filled().toJson();
    ChargerBasics next({
      ChargerKind kind = ChargerKind.acCharger,
      String property = 'individual',
    }) => ChargerBasics.fromMap({
      ..._home.toMap(),
      'kind': kind.name,
      'property': property,
    })!;
    Map<String, dynamic>? start(ChargerBasics to, {Object? draft}) =>
        detailsForChange(
          next: to,
          currentKind: ChargerKind.acCharger,
          currentProperty: 'individual',
          details: old,
          draft: draft,
        );

    test('same place and type: the old answers are filled in', () {
      expect(start(next())?['name'], 'Green Leaf Cafe');
    });
    test('home changed to business: everything is asked again', () {
      expect(start(next(property: 'commercial')), isNull);
    });
    test('another charger type: everything is asked again', () {
      expect(start(next(kind: ChargerKind.dcFast)), isNull);
    });
    test('an unfinished change is picked up where it was left', () {
      final ChargerBasics business = next(property: 'commercial');
      final draft = {
        ...business.toMap(),
        'details': {...old, 'name': 'Half done'},
      };
      expect(start(business, draft: draft)?['name'], 'Half done');
      // Back to home: that change no longer fits, the real answers do.
      expect(start(next(), draft: draft)?['name'], 'Green Leaf Cafe');
    });
    test('old answers of another type are never shown', () {
      expect(
        detailsForChange(
          next: next(kind: ChargerKind.dcFast),
          currentKind: ChargerKind.dcFast,
          currentProperty: 'individual',
          details: old, // still a wallbox
        ),
        isNull,
      );
    });
  });

  test('a name needs 3 characters and real letters', () {
    for (final v in ['', 'a', 'ab', '  a  ', '123', '...']) {
      expect(nameOk(v), isFalse, reason: v);
    }
    for (final v in ['Abi', 'No 5 Main Road', 'வீடு']) {
      expect(nameOk(v), isTrue, reason: v);
    }
    expect(missingFor(_filled()), isNull);
    expect(missingFor(_filled(name: 'G')), contains('name'));
  });

  test('every plug keeps at least one cable, four at most', () {
    p2.Charger c = const p2.Charger(
      id: 'c1',
      p1: p2.Phase1Charger.dc,
      cat: p2.ChargerCat.dcFast,
      conn: ['ccs2'],
      guns: [
        Gun(id: 'A', connector: 'ccs2'),
        Gun(id: 'B', connector: 'ccs2'),
        Gun(id: 'C', connector: 'ccs2'),
        Gun(id: 'D', connector: 'ccs2'),
      ],
    );
    c = withSyncedGuns(c.copyWith(conn: ['ccs2', 'chademo']));
    expect(c.guns.length, 4);
    expect(gunsOf(c, 'chademo'), 1);
    c = withSyncedGuns(c.copyWith(conn: ['chademo']));
    expect(c.guns.length, 1);
  });

  group('host home', () {
    Future<List<Charger>> pump(
      WidgetTester t,
      List<Charger> list, {
      Size size = const Size(390, 844),
      double nav = 0,
      VoidCallback? onAdd,
    }) async {
      final List<Charger> opened = [];
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      t.view.padding = FakeViewPadding(top: 24, bottom: nav);
      addTearDown(t.view.reset);
      await t.pumpWidget(
        Provider<EngagementRepository>.value(
          value: _Engagement(),
          child: MaterialApp(
            theme: buildPbTheme(),
            home: Scaffold(
              body: HostTab(
                data: HomeData(
                  chargers: list,
                  loading: false,
                  hasError: false,
                  firstName: 'Asha',
                  profileIncomplete: false,
                  notifCount: 0,
                ),
                onAdd: onAdd ?? () {},
                onEdit: (_) {},
                onShowOnMap: (_) {},
                onDetails: opened.add,
                onBell: () {},
                onProfile: () {},
              ),
            ),
          ),
        ),
      );
      await t.pump(const Duration(seconds: 1));
      return opened;
    }

    final List<Charger> two = [
      _charger('a', kind: ChargerKind.homeSocket, live: true),
      _charger('b', status: Charger.underReview),
    ];

    testWidgets('All lists every charger, also the ones not live', (t) async {
      await pump(t, two, size: const Size(390, 1400));
      expect(find.byType(ChargerCard), findsNWidgets(2));
      expect(find.text('Live'), findsOneWidget);
      expect(find.text('In review'), findsOneWidget);
      expect(find.text('Draft'), findsNothing);

      await t.tap(find.text('AC Charger'));
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(ChargerCard), findsOneWidget);
      await t.tap(find.text('All'));
      await t.pump(const Duration(seconds: 1));
      expect(find.byType(ChargerCard), findsNWidgets(2));
    });

    testWidgets('Add stays in view on a small phone', (t) async {
      int added = 0;
      await pump(
        t,
        [for (int i = 0; i < 6; i++) _charger('$i')],
        size: const Size(320, 568),
        nav: 48,
        onAdd: () => added++,
      );
      final Finder add = find.bySemanticsLabel('Add a charger');
      final Rect before = t.getRect(add);
      expect(before.bottom, lessThan(568 - 48));
      expect(before.right, lessThanOrEqualTo(320));
      await t.drag(find.byType(ChargerCard).first, const Offset(0, -400));
      await t.pump(const Duration(seconds: 1));
      expect(t.getRect(add), before);
      // Nothing is drawn over it.
      await t.tap(add);
      expect(added, 1);
    });

    testWidgets('the next step shows when it is the host\'s turn', (t) async {
      final opened = await pump(t, [
        _charger('a', status: Charger.needsChanges),
      ]);
      expect(find.text('Needs a fix'), findsOneWidget);
      await t.tap(find.text('Fix it'));
      expect(opened.single.id, 'a');
      await pump(t, [_charger('a', live: true, change: _home)]);
      expect(find.text('Finish your changes'), findsOneWidget);
    });
  });

  testWidgets('the Driver / Host switch answers at once', (t) async {
    final _Side state = _Side();
    await t.pumpWidget(
      ChangeNotifierProvider<OnboardingState>.value(
        value: state,
        child: MaterialApp(
          home: Scaffold(
            body: SideSwitch(onChanged: state.switchTo),
          ),
        ),
      ),
    );
    expect(state.tab, HomeTab.charge);
    await t.tap(find.text('Host'));
    await t.pumpAndSettle();
    expect(state.tab, HomeTab.host);
    await t.tap(find.text('Driver'));
    await t.pumpAndSettle();
    expect(state.tab, HomeTab.charge);
  });

  testWidgets('the change sheet says what will happen', (t) async {
    ChangeChoice? choice;
    Future<void> open(Charger c) async {
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async =>
                    choice = await showChangeChargerSheet(context, c),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
    }

    await open(_charger('a', live: true));
    expect(find.text('Change this charger?'), findsOneWidget);
    expect(find.textContaining('Drivers keep seeing'), findsOneWidget);
    await t.tap(find.text('Start'));
    await t.pumpAndSettle();
    expect(choice, ChangeChoice.start);

    await open(_charger('a', change: _home));
    expect(find.text('Finish your changes?'), findsOneWidget);
    await t.tap(find.text('Throw away my changes'));
    await t.pumpAndSettle();
    expect(choice, ChangeChoice.discard);
  });

  group('the seven steps', () {
    Future<void> pump(
      WidgetTester t,
      _Answers answers, {
      Size size = const Size(390, 844),
      Charger? charger,
    }) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: Phase2Host(
            data: phase1DataFor(charger ?? _charger('a'), ''),
            registration: answers,
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    bool enabled(WidgetTester t) =>
        t.widget<PbButton>(find.byType(PbButton).last).onPressed != null;

    Future<void> next(WidgetTester t) async {
      expect(enabled(t), isTrue);
      await t.tap(find.byType(PbButton).last);
      await t.pumpAndSettle();
    }

    testWidgets('one letter is not a name', (t) async {
      await pump(t, _Answers());
      await t.ensureVisible(find.text('Cars'));
      await t.pumpAndSettle();
      await t.tap(find.text('Cars'));
      await t.enterText(find.byType(TextField), 'a');
      await t.pumpAndSettle();
      expect(find.text('Use at least 3 characters.'), findsOneWidget);
      expect(enabled(t), isFalse);
      await t.enterText(find.byType(TextField), 'Abi');
      await t.pumpAndSettle();
      expect(enabled(t), isTrue);
      await t.pump(const Duration(seconds: 1)); // the autosave
    });

    for (final Size size in const [Size(390, 844), Size(320, 568)]) {
      testWidgets('filled in: every step, then sent (${size.width})', (
        t,
      ) async {
        final answers = _Answers(_filled());
        await pump(t, answers, size: size);
        for (final String title in [
          'Tell us about your place',
          'Show drivers your spot',
          'Which plug do you have?',
          'Set your price',
          'When can drivers come?',
          'Which days and hours?',
          'What can drivers use here?',
        ]) {
          expect(find.text(title), findsOneWidget);
          await next(t);
        }
        expect(find.text('One last look'), findsOneWidget);
        await next(t);
        expect(find.text("Sent! You're all done"), findsOneWidget);
        expect(answers.saved?.status, p2.RegStatus.finalReview);
      });
    }

    testWidgets('Edit on the last step comes back to it', (t) async {
      final answers = _Answers(_filled());
      await pump(t, answers, size: const Size(390, 1200));
      for (int i = 0; i < 7; i++) {
        await next(t);
      }
      await t.tap(find.bySemanticsLabel('Edit Open'));
      await t.pumpAndSettle();
      await next(t); // at set times
      expect(find.text('Which days and hours?'), findsOneWidget);
      await next(t);
      expect(find.text('One last look'), findsOneWidget);
      // Back still goes to the step before.
      await t.tap(find.bySemanticsLabel('Back'));
      await t.pumpAndSettle();
      expect(find.text('What can drivers use here?'), findsOneWidget);
    });

    testWidgets("When I'm free skips the hours", (t) async {
      final answers = _Answers(_filled());
      await pump(t, answers);
      for (int i = 0; i < 4; i++) {
        await next(t);
      }
      await t.tap(find.text("When I'm free"));
      await t.pumpAndSettle();
      await next(t);
      expect(find.text('What can drivers use here?'), findsOneWidget);
      await t.pump(const Duration(seconds: 1));
    });

    testWidgets('not sure of the socket: told what is needed', (t) async {
      final answers = _Answers(
        _filled().copyWith(
          chargers: const [
            p2.Charger(
              id: 'c1',
              p1: p2.Phase1Charger.socket,
              photos: [_photo],
            ),
          ],
        ),
      );
      await pump(
        t,
        answers,
        charger: _charger('a', kind: ChargerKind.homeSocket),
        size: const Size(390, 1200),
      );
      await next(t);
      await next(t);
      expect(find.text('Which socket do you have?'), findsOneWidget);
      expect(enabled(t), isFalse);
      await t.tap(find.text("I'm not sure, help me"));
      await t.pumpAndSettle();
      await next(t);
      expect(find.text("That's okay"), findsOneWidget);
      await next(t); // on to the hours: no price without a socket
      await next(t);
      await next(t);
      await next(t);
      expect(find.textContaining('Pick your socket'), findsOneWidget);
      expect(enabled(t), isFalse);
      await t.pump(const Duration(seconds: 1));
    });
  });
}
