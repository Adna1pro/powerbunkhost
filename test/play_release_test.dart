import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/models/charge_request.dart';
import 'package:powerbunkhost/services/app_version_service.dart';
import 'package:powerbunkhost/widgets/host_requests.dart';
import 'package:powerbunkhost/widgets/terms_note.dart';
import 'package:powerbunkhost/widgets/update_gate.dart';

void main() {
  test('only builds below minBuildAndroid must update', () {
    expect(AppVersionService.isTooOld(4, {'minBuildAndroid': 5}), isTrue);
    expect(AppVersionService.isTooOld(5, {'minBuildAndroid': 5}), isFalse);
    expect(AppVersionService.isTooOld(5, null), isFalse);
    expect(AppVersionService.isTooOld(5, {'minBuildAndroid': 'x'}), isFalse);
  });

  testWidgets('the update screen covers the app and goes away again', (
    t,
  ) async {
    final StreamController<bool> old = StreamController<bool>();
    addTearDown(old.close);
    await t.pumpWidget(
      MaterialApp(
        builder: (_, child) => UpdateGate(tooOld: old.stream, child: child!),
        home: const Scaffold(body: Text('map')),
      ),
    );
    expect(find.text('Update now'), findsNothing);
    old.add(true);
    await t.pumpAndSettle();
    expect(find.text('Update now'), findsOneWidget);
    expect(find.text('map').hitTestable(), findsNothing);
    old.add(false);
    await t.pumpAndSettle();
    expect(find.text('map').hitTestable(), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a host can report or block the driver of a request', (t) async {
    final List<HostAnswer> answers = [];
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 340,
            child: HostRequestTile(
              request: ChargeRequest(
                id: 'r1',
                status: RequestStatus.pending,
                driverUid: 'd1',
                driverName: 'Asha',
                driverPhone: '',
                hostUid: 'h1',
                chargerId: 'c1',
                chargerName: 'Home',
                lat: 0,
                lng: 0,
                vehicle: '',
                plugs: const [],
                etaMin: 0,
                note: '',
                createdAt: DateTime.now(),
              ),
              onAnswer: (_, a) => answers.add(a),
            ),
          ),
        ),
      ),
    );
    for (final String item in ['Report driver', 'Block driver']) {
      await t.tap(find.byTooltip('Report or block'));
      await t.pumpAndSettle();
      await t.tap(find.text(item));
      await t.pumpAndSettle();
    }
    expect(answers, [HostAnswer.report, HostAnswer.block]);
    expect(t.takeException(), isNull);
  });

  testWidgets('the terms line names both documents', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(width: 312, child: TermsNote(action: 'Send code')),
        ),
      ),
    );
    expect(find.text('Terms of Service'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
