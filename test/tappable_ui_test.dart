import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:powerbunkhost/core/tokens.dart';
import 'package:powerbunkhost/features/charge/charge_widgets.dart';
import 'package:powerbunkhost/widgets/pb_confirm_dialog.dart';
import 'package:powerbunkhost/widgets/pb_motion.dart';
import 'package:powerbunkhost/widgets/pb_pressable.dart';
import 'package:powerbunkhost/widgets/saved_widgets.dart';

/// The parts of the redesign that must feel tappable, and still do their job.
void main() {
  Widget app(Widget child, {bool still = false, double scale = 1}) =>
      MaterialApp(
        builder: (context, c) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: still,
            textScaler: TextScaler.linear(scale),
          ),
          child: c!,
        ),
        home: Scaffold(body: child),
      );

  Color? cardColor(WidgetTester t) {
    final AnimatedContainer c = t.widget(
      find
          .descendant(
            of: find.byType(ChargeRowCard),
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    return (c.decoration! as BoxDecoration).color;
  }

  ChargeRowCard card(VoidCallback onTap, {VoidCallback? onOpen}) =>
      ChargeRowCard(
        name: 'Zeon Charging Station with a long name',
        meta: '180 kW · CCS2 · 2 ports',
        distance: '1.2 km',
        tag: const ChargeLiveBadge(text: '1 of 2 free', free: true),
        nameTag: const ChargeTag('Powerbunk', strong: true),
        selected: false,
        onTap: onTap,
        onOpen: onOpen,
      );

  testWidgets('a charger card lights up while touched and opens on tap', (
    t,
  ) async {
    int taps = 0;
    await t.pumpWidget(app(card(() => taps++)));
    expect(cardColor(t), PbColors.white);

    final TestGesture g = await t.startGesture(
      t.getCenter(find.byType(ChargeRowCard)),
    );
    await t.pump(const Duration(milliseconds: 120));
    expect(cardColor(t), PbColors.mintTint);
    await g.up();
    await t.pump(const Duration(milliseconds: 300));
    expect(cardColor(t), PbColors.white);
    expect(taps, 1);
  });

  testWidgets('a quick tap in a scrolling list is still visible', (t) async {
    int taps = 0;
    await t.pumpWidget(app(ListView(children: [card(() => taps++)])));
    await t.tap(find.byType(ChargeRowCard));
    await t.pump(const Duration(milliseconds: 20));
    expect(taps, 1);
    expect(cardColor(t), PbColors.mintTint);
    await t.pump(PbPressable.minHold);
    await t.pump();
    expect(cardColor(t), PbColors.white);
  });

  testWidgets('scrolling the list does not open a charger', (t) async {
    int taps = 0;
    await t.pumpWidget(
      app(
        ListView(children: [for (int i = 0; i < 20; i++) card(() => taps++)]),
      ),
    );
    await t.drag(find.byType(ChargeRowCard).first, const Offset(0, -200));
    await t.pump(const Duration(seconds: 1));
    expect(taps, 0);
  });

  testWidgets('the arrow can do something else than the card', (t) async {
    int card_ = 0, open = 0;
    await t.pumpWidget(app(card(() => card_++, onOpen: () => open++)));
    await t.tap(find.bySemanticsLabel('Open charger'));
    await t.pump(const Duration(milliseconds: 300));
    expect((card_, open), (0, 1));
  });

  testWidgets('Nearby / Saved: each whole half switches', (t) async {
    bool? saved;
    await t.pumpWidget(
      app(
        SheetModeChips(
          showSaved: false,
          savedCount: 2,
          onChanged: (v) => saved = v,
        ),
      ),
    );
    final Rect r = t.getRect(find.byType(SheetModeChips));
    await t.tapAt(Offset(r.right - 14, r.top + 27));
    expect(saved, isTrue);
    await t.tapAt(Offset(r.left + 14, r.top + 27));
    expect(saved, isFalse);
    await t.pump(const Duration(milliseconds: 300));
  });

  testWidgets('narrow phone with large text does not overflow', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      app(
        ListView(
          padding: const EdgeInsets.all(24),
          children: [
            SheetModeChips(showSaved: true, savedCount: 12, onChanged: (_) {}),
            card(() {}),
          ],
        ),
        scale: 1.3,
      ),
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('"Remove animations" shows rows at once', (t) async {
    await t.pumpWidget(
      app(const PbRise(index: 3, child: Text('row')), still: true),
    );
    expect(find.byType(Opacity), findsNothing);
    expect(find.text('row'), findsOneWidget);
  });

  testWidgets('confirm pop-up returns the choice', (t) async {
    bool? answer;
    await t.pumpWidget(
      app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async => answer = await showPbConfirm(
              context,
              title: 'Remove?',
              message: 'Really?',
              confirmLabel: 'Remove',
            ),
            child: const Text('go'),
          ),
        ),
      ),
    );
    for (final (String button, bool want) in [
      ('Cancel', false),
      ('Remove', true),
    ]) {
      await t.tap(find.text('go'));
      await t.pumpAndSettle();
      await t.tap(find.text(button));
      await t.pumpAndSettle();
      expect(answer, want);
    }
    // Tapping outside counts as "no".
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    await t.tapAt(const Offset(5, 590));
    await t.pumpAndSettle();
    expect(answer, isFalse);
  });
}
