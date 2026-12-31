import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/p2/features/phase2/data/photo_store.dart';
import 'package:powerbunkhost/p2/features/phase2/data/repositories.dart';
import 'package:powerbunkhost/p2/features/phase2/models/gun.dart';
import 'package:powerbunkhost/p2/features/phase2/models/models.dart';
import 'package:powerbunkhost/p2/features/phase2/state/registration_controller.dart';
import 'package:powerbunkhost/p2/phase2_host.dart';
import 'package:powerbunkhost/services/api/team_api_repositories.dart';
import 'package:powerbunkhost/widgets/pb_button.dart';

import 'support/team_api_stand_in.dart';

class _Answers implements RegistrationRepository {
  _Answers(this.saved);
  Registration saved;
  int saves = 0;

  @override
  Future<Registration?> load() async => saved;

  @override
  Future<void> save(Registration r) async {
    saves++;
    saved = r;
  }
}

/// Finishes an upload only when the test says so.
class _Store implements PhotoStore {
  final List<(String, PhotoKind, Completer<StoredPhoto>)> sent = [];

  @override
  Future<StoredPhoto> upload(String path, PhotoKind kind) {
    final c = Completer<StoredPhoto>();
    sent.add((path, kind, c));
    return c.future;
  }

  void finish(int i, String id) =>
      sent[i].$3.complete(StoredPhoto(id, 'https://s3.test/$id'));
}

const Photo _ok = Photo(path: 'a.jpg', state: PhotoState.ok, id: 'one');

Registration _filled({List<Photo> photos = const [], List<Photo>? parking}) =>
    Registration(
      name: 'Green Leaf Cafe',
      vehicles: const {'4w'},
      common: const Availability(mode: AvMode.flex),
      status: RegStatus.corrections,
      parking: parking ?? photos,
      chargers: [
        Charger(
          id: 'c1',
          p1: Phase1Charger.wallbox,
          cat: ChargerCat.acWallbox,
          conn: const ['type2'],
          price: 13,
          serial: 'PB12345',
          guns: const [Gun(id: 'A', connector: 'type2')],
          photos: photos,
        ),
      ],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('adding a photo', () {
    late _Store store;
    late _Answers answers;
    late ProviderContainer box;
    RegistrationController ctrl() => box.read(regProvider.notifier);
    List<Photo> mine() => box.read(regProvider).chargers.single.photos;

    Future<void> start(Registration r) async {
      store = _Store();
      answers = _Answers(r);
      box = ProviderContainer(
        overrides: [
          registrationRepoProvider.overrideWithValue(answers),
          photoStoreProvider.overrideWithValue(store),
        ],
      );
      addTearDown(box.dispose);
      await ctrl().init();
    }

    test('is saved with the id the server gave', () async {
      await start(_filled());
      final done = ctrl().addPhoto(0, 'x.jpg');
      expect(mine().single.state, PhotoState.uploading);
      store.finish(0, 'new');
      expect(await done, isNull);
      expect(
        (mine().single.state, mine().single.stored),
        (PhotoState.ok, 'new'),
      );
      await ctrl().flush();
      expect(answers.saved.chargers.single.photos.single.id, 'new');
      final parking = ctrl().addPhoto(-1, 'p.jpg');
      store.finish(1, 'park');
      await parking;
      expect(store.sent.map((s) => s.$2), [
        PhotoKind.charger,
        PhotoKind.parking,
      ]);
    });

    test('a failed replacement keeps the old photo on the server', () async {
      await start(_filled(photos: const [_ok]));
      final done = ctrl().addPhoto(0, 'x.jpg', 0);
      expect(mine().single.stored, 'one');
      store.sent[0].$3.completeError(const SocketException('offline'));
      expect(await done, contains('Check your connection'));
      expect(
        (mine().single.state, mine().single.stored),
        (PhotoState.failed, 'one'),
      );
      // It survives closing the app, and Try again finishes the job.
      expect(Photo.fromJson(mine().single.toJson()).stored, 'one');
      final again = ctrl().retryPhoto(0, 0);
      store.finish(1, 'two');
      expect(await again, isNull);
      expect(mine().single.stored, 'two');
    });

    test('the reason of a refused photo is told', () async {
      await start(_filled());
      final done = ctrl().addPhoto(0, 'x.jpg');
      store.sent[0].$3.completeError(const PhotoRefused('Too small.'));
      expect(await done, 'Too small.');
    });

    test('removing one while two are sending', () async {
      await start(_filled());
      final a = ctrl().addPhoto(0, 'a.jpg'), b = ctrl().addPhoto(0, 'b.jpg');
      ctrl().removePhoto(0, 0);
      store
        ..finish(0, 'A')
        ..finish(1, 'B');
      await Future.wait([a, b]);
      expect(mine().map((p) => p.id), ['B']);
    });

    test('never more than three', () async {
      await start(_filled(photos: const [_ok, _ok, _ok]));
      await ctrl().addPhoto(0, 'x.jpg');
      expect(store.sent, isEmpty);
    });

    test('sending needs both kinds, all added', () async {
      await start(_filled(photos: const [_ok], parking: const []));
      expect(await ctrl().submitNow(), contains('parking spot'));
      expect(answers.saves, 0);
    });
  });

  group('the photo step', () {
    setUpAll(() async {
      final font = FontLoader('PlusJakartaSans');
      for (final w in ['Regular', 'Medium', 'SemiBold']) {
        final f = File('assets/fonts/PlusJakartaSans-$w.ttf');
        font.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      }
      await font.load();
    });

    Future<void> pump(WidgetTester t, _Answers a, Size size) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: Phase2Host(
            data: Phase1Data.fallback,
            registration: a,
            photos: _Store(),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    PbButton button(WidgetTester t) =>
        t.widget<PbButton>(find.byType(PbButton).last);
    Future<void> next(WidgetTester t) async {
      await t.tap(find.byType(PbButton).last);
      await t.pumpAndSettle();
    }

    testWidgets('comes second of seven and needs a photo of each', (t) async {
      await pump(t, _Answers(_filled()), const Size(390, 844));
      await next(t);
      expect(find.text('Show drivers your spot'), findsOneWidget);
      expect(find.text('Step 2 of 7'), findsOneWidget);
      expect(button(t).onPressed, isNull);
      expect(find.text('Add at least 1 photo of each.'), findsOneWidget);
    });

    for (final size in const [Size(390, 844), Size(320, 568)]) {
      testWidgets('all seven steps, then sent (${size.width})', (t) async {
        final a = _Answers(_filled(photos: const [_ok]));
        await pump(t, a, size);
        for (final (i, title) in const [
          'Tell us about your place',
          'Show drivers your spot',
          'Which plug do you have?',
          'Set your price',
          'When can drivers come?',
          'What can drivers use here?',
        ].indexed) {
          expect(find.text(title), findsOneWidget);
          expect(find.text('Step ${i + 1} of 7'), findsOneWidget);
          await next(t);
        }
        expect(find.text('1 of charger, 1 of parking'), findsOneWidget);
        await next(t);
        expect(find.text("Sent! You're all done"), findsOneWidget);
        expect(a.saved.status, RegStatus.finalReview);
      });
    }
  });

  group('sending the file', () {
    late TeamApiStandIn server;
    late File file;
    const at = 'POST /me/chargers/7/photos/uploads';
    setUp(() {
      server = TeamApiStandIn();
      server.fixed[at] = {
        'success': true,
        'record': {
          'uploadId': 'u1',
          'url': 'https://s3.test/bucket/incoming/u1?sig=x',
          'headers': {'Content-Type': 'image/jpeg'},
        },
      };
      server.fixed['PUT /incoming/u1'] = {};
      server.fixed['$at/u1/complete'] = {
        'success': true,
        'record': {'id': 'u1', 'url': 'https://s3.test/view'},
      };
      file = File('${Directory.systemTemp.createTempSync().path}/x')
        ..writeAsBytesSync([0xFF, 0xD8, 0xFF, 1, 2]);
    });
    Future<StoredPhoto> go() => TeamChargerRepository(
      server.client,
    ).photosFor('7').upload(file.path, PhotoKind.parking);

    test('asks, sends without the sign-in token, completes', () async {
      server.loseAnswerOnce.add('$at/u1/complete');
      expect((await go()).id, 'u1');
      expect(server.bodyOf(at), {
        'category': 'PARKING',
        'contentType': 'image/jpeg',
        'bytes': 5,
      });
      final put = server.seen.firstWhere((r) => r.method == 'PUT');
      expect(put.headers.containsKey('authorization'), isFalse);
      expect(
        put.headers['content-type'] ?? put.headers['Content-Type'],
        'image/jpeg',
      );
      expect(put.bodyBytes, hasLength(5));
    });

    test('a file that is no photo is not sent', () async {
      file.writeAsStringSync('hello');
      await expectLater(go(), throwsA(isA<PhotoRefused>()));
      expect(server.seen, isEmpty);
      file.deleteSync();
      await expectLater(go(), throwsA(isA<PhotoRefused>()));
    });
  });
}
