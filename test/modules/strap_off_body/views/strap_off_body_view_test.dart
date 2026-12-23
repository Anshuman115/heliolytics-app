// ignore_for_file: deprecated_member_use

import 'package:heliolytics/core/widgets/components/components.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/modules/strap_off_body/controllers/strap_off_body_controller.dart';
import 'package:heliolytics/modules/strap_off_body/views/strap_off_body_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../strap_off_body_test_support.dart';

Future<OffBodyFixture> _pump(
  WidgetTester tester,
  OffBodyFixture fixture, {
  TdMode mode = TdMode.light,
  TdDayState day = TdDayState.on,
}) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, day, const StrapOffBodyView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('on shows On, the on wrist chip, the steps and both switches', (
    tester,
  ) async {
    await _pump(tester, OffBodyFixture());
    expect(find.text('Off-body reminder'), findsOneWidget);
    expect(find.text('On'), findsOneWidget);
    expect(find.text('on wrist \u00b7 07:12'), findsOneWidget);
    expect(find.text('HOW IT HAPPENS'), findsOneWidget);
    expect(find.text('Strap leaves wrist'), findsOneWidget);
    expect(find.text('Strap buzzes once'), findsWidgets);
    expect(find.text('Phone says \u201cStrap is off\u201d'), findsOneWidget);
    expect(find.text('Off-body buzz'), findsOneWidget);
    expect(find.text('Phone note'), findsOneWidget);
    expect(find.text('Shows \u201cStrap is off\u201d'), findsOneWidget);
    expect(find.text('Not while charging.'), findsOneWidget);
  });

  testWidgets('off shows Off, not watching and both switches off', (
    tester,
  ) async {
    await _pump(
      tester,
      OffBodyFixture(reminderValue: onReminder.copyWith(buzz: false)),
    );
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('not watching'), findsOneWidget);
    expect(find.text("Strap won't buzz when removed."), findsOneWidget);
  });

  testWidgets('offline shows the banner, last read and the connect line', (
    tester,
  ) async {
    await _pump(tester, OffBodyFixture(bandState: unlinked));
    expect(find.text('Strap disconnected'), findsOneWidget);
    expect(find.text('Reminder needs the strap.'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
    expect(find.text('last read'), findsOneWidget);
    expect(find.text('Connect to change this.'), findsOneWidget);
  });

  testWidgets('blocked shows the banner and the strap still buzzes', (
    tester,
  ) async {
    await _pump(tester, OffBodyFixture(notesOn: false));
    expect(find.text('Phone notes blocked'), findsOneWidget);
    expect(find.text('Allow notifications.'), findsOneWidget);
    expect(find.text('Allow'), findsOneWidget);
    expect(find.text('on wrist \u00b7 07:12'), findsOneWidget);
    expect(find.text('The strap still buzzes.'), findsOneWidget);
  });

  testWidgets('saving shows the saving chip', (tester) async {
    final fixture = await _pump(tester, OffBodyFixture());
    fixture.writeGate = Completer<void>();
    final write = fixture.controller.setBuzz(false);
    await tester.pump();
    expect(find.text('saving\u2026'), findsWidgets);
    fixture.writeGate!.complete();
    await write;
    await tester.pumpAndSettle();
  });

  testWidgets('saved shows the Reminder on toast', (tester) async {
    final fixture = await _pump(tester, OffBodyFixture());
    await fixture.controller.setBuzz(true);
    await tester.pumpAndSettle();
    expect(fixture.controller.saved.value, isTrue);
    expect(find.text('Reminder on'), findsOneWidget);
    expect(fixture.controller.state, StrapOffBodyPageState.on);
  });

  testWidgets('save failed shows the Couldn\'t change it toast', (
    tester,
  ) async {
    final fixture = OffBodyFixture(writeError: StateError('write'));
    await _pump(tester, fixture);
    await fixture.controller.setBuzz(false);
    await tester.pumpAndSettle();
    expect(fixture.controller.saveFailed.value, isTrue);
    expect(find.text("Couldn't change it"), findsOneWidget);
  });

  testWidgets('tapping the buzz switch calls the controller once', (
    tester,
  ) async {
    final fixture = await _pump(tester, OffBodyFixture());
    await tester.tap(find.text('Off-body buzz'));
    await tester.pumpAndSettle();
    // The row text alone does not toggle; the switch does.
    expect(fixture.buzzWrites, isEmpty);

    final toggle = find.byWidgetPredicate(
      (widget) => widget.runtimeType.toString() == 'TdToggle',
    );
    expect(toggle, findsWidgets);
    await tester.tap(toggle.first);
    await tester.pumpAndSettle();
    expect(fixture.buzzWrites, [false]);
  });

  testWidgets('a second tap while saving writes nothing more', (tester) async {
    final fixture = await _pump(tester, OffBodyFixture());
    fixture.writeGate = Completer<void>();
    final write = fixture.controller.setBuzz(false);
    await tester.pump();
    expect(fixture.controller.saving.value, isTrue);
    final second = await fixture.controller.setBuzz(true);
    expect(second, isFalse);
    expect(fixture.buzzWrites, [false]);
    fixture.writeGate!.complete();
    await write;
    await tester.pumpAndSettle();
  });

  testWidgets('the Connect banner action asks the strap to connect', (
    tester,
  ) async {
    final fixture = await _pump(tester, OffBodyFixture(bandState: unlinked));
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(fixture.connectCalls, 1);
  });

  testWidgets('the Allow banner action asks for notes and reads again', (
    tester,
  ) async {
    final fixture = await _pump(tester, OffBodyFixture(notesOn: false));
    expect(find.text('Phone notes blocked'), findsOneWidget);
    fixture.notes = true;
    await tester.tap(find.text('Allow'));
    await tester.pumpAndSettle();
    expect(fixture.controller.state, StrapOffBodyPageState.on);
  });

  testWidgets('a failed read offers Try again and no switches', (tester) async {
    final fixture = OffBodyFixture(readError: StateError('x'));
    await _pump(tester, fixture);
    await tester.pump();

    expect(find.text('Not loaded'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.byType(TdToggle), findsNothing);
  });

  test('a refusal for good opens settings', () async {
    final fixture = OffBodyFixture(notesOn: false)..blocked = true;

    await fixture.controller.allowNotifications();

    expect(fixture.settingsOpened, 1);
  });
}
