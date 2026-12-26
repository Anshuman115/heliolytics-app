// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/modules/sleep_edit/controllers/adjust_sleep_controller.dart';
import 'package:heliolytics/modules/sleep_edit/views/sleep_edit_copy.dart';
import 'package:heliolytics/modules/sleep_edit/views/adjust_sleep_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../sleep_edit_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  AdjustSleepFixture fixture, {
  TdMode mode = TdMode.light,
  bool settle = true,
}) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 864);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 864),
        child: themed(mode, TdDayState.on, const AdjustSleepView()),
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
}

bool _saveDisabled(WidgetTester tester) {
  final button = tester.widget<TdButton>(
    find.widgetWithText(TdButton, 'Save').last,
  );
  return button.disabled;
}

void main() {
  setUpAll(loadOpenPencilFonts);
  setUpAll(registerSleepEditFallbacks);
  tearDown(resetGetx);

  for (final mode in [TdMode.light, TdMode.dark]) {
    testWidgets(
      'the strap night shows its length and both handles (${mode.name})',
      (tester) async {
        await _pump(tester, AdjustSleepFixture.trimBar(), mode: mode);

        expect(find.text('7h 46m'), findsOneWidget);
        expect(find.text('22:58 \u2192 06:44 in bed'), findsOneWidget);
        expect(find.text('DRAG THE ENDS'), findsOneWidget);
        expect(find.text('edited'), findsNothing);
        expect(_saveDisabled(tester), isTrue);
      },
    );
  }

  testWidgets('a moved handle offers the save and names the strap times', (
    tester,
  ) async {
    await _pump(tester, AdjustSleepFixture.trimming());

    expect(find.text('edited'), findsOneWidget);
    expect(find.text("Use the strap's times"), findsOneWidget);
    expect(_saveDisabled(tester), isFalse);
  });

  testWidgets('the strap times on an edited night enable Save and send them', (
    tester,
  ) async {
    final fixture = AdjustSleepFixture.edited();
    await _pump(tester, fixture);
    expect(find.text('edited'), findsOneWidget);
    expect(_saveDisabled(tester), isTrue);

    await tester.tap(find.text("Use the strap's times"));
    await tester.pumpAndSettle();

    expect(find.text("strap's times"), findsOneWidget);
    expect(_saveDisabled(tester), isFalse);
    await tester.tap(find.widgetWithText(TdButton, 'Save').last);
    await tester.pumpAndSettle();

    expect(fixture.sent.single.toJson(), {
      'start': '2026-11-30T17:28:00.000Z',
      'end': '2026-12-01T01:14:00.000Z',
    });
    expect(find.text("strap's times"), findsOneWidget);
    expect(find.text('edited'), findsNothing);
  });

  testWidgets('a nap trims with its own pill and a shorter duration', (
    tester,
  ) async {
    await _pump(tester, AdjustSleepFixture.nap());

    expect(find.text('42m'), findsOneWidget);
    expect(find.text('nap'), findsOneWidget);
    expect(find.text('heart rate barely dropped'), findsOneWidget);
  });

  testWidgets('a wake before bed asks for the handles, not the length', (
    tester,
  ) async {
    await _pump(tester, AdjustSleepFixture.invalid());

    expect(find.text('Up is before bed'), findsOneWidget);
    expect(find.text('check times'), findsOneWidget);
    expect(find.text('Wake is before bed'), findsOneWidget);
    expect(find.text('Move a handle to fix it.'), findsOneWidget);
    expect(_saveDisabled(tester), isTrue);
  });

  testWidgets('a failed save keeps the edits and offers the retry', (
    tester,
  ) async {
    await _pump(tester, AdjustSleepFixture.saveFailed());

    expect(find.text("Couldn't save times"), findsOneWidget);
    expect(find.text('No cloud. Edits kept.'), findsOneWidget);
    expect(find.text('not saved'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('a failed save shows the server message', (tester) async {
    await _pump(
      tester,
      AdjustSleepFixture.saveFailed(message: 'Wake is before bed'),
    );

    expect(find.text("Couldn't save times"), findsOneWidget);
    expect(find.text('Wake is before bed'), findsOneWidget);
    expect(find.text('No cloud. Edits kept.'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('a saved night reports the score and stops offering the save', (
    tester,
  ) async {
    await _pump(tester, AdjustSleepFixture.saved());

    expect(find.textContaining('Times saved'), findsOneWidget);
    expect(find.textContaining('85'), findsWidgets);
    expect(find.text('edited'), findsOneWidget);
    expect(_saveDisabled(tester), isTrue);
  });

  testWidgets('a night that did not arrive offers the retry', (tester) async {
    await _pump(tester, AdjustSleepFixture.failed());

    expect(find.text('Could not load'), findsOneWidget);
    expect(find.text("Sleep times didn't arrive."), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('a waiting read draws the skeleton, not the handles', (
    tester,
  ) async {
    await _pump(tester, AdjustSleepFixture.loading(), settle: false);
    await tester.pump();

    expect(find.text('7h 46m'), findsNothing);
    expect(find.text('DRAG THE ENDS'), findsNothing);
  });

  testWidgets('a stepper at the strap time is off, not silently ignored', (
    tester,
  ) async {
    await _pump(tester, AdjustSleepFixture.trimBar());
    TdTap stepper(String label) => tester.widget<TdTap>(
      find.byWidgetPredicate((w) => w is TdTap && w.label == label),
    );

    expect(stepper(SleepEditCopy.earlier('BED')).onTap, isNull);
    expect(stepper(SleepEditCopy.later('BED')).onTap, isNotNull);
  });

  testWidgets('Save says Saving while the write runs', (tester) async {
    final fixture = AdjustSleepFixture.trimming();
    await _pump(tester, fixture);
    final controller = Get.find<AdjustSleepController>();
    controller.saving.value = true;
    await tester.pump();

    expect(find.text(SleepEditCopy.saving), findsOneWidget);
  });

  testWidgets('leaving with moved handles asks first', (tester) async {
    await _pump(tester, AdjustSleepFixture.trimming());

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsOneWidget);
  });

  testWidgets('a screen reader hears each clock with its end', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, AdjustSleepFixture.trimBar());

    expect(find.bySemanticsLabel('BED 22:58'), findsOneWidget);
    expect(find.bySemanticsLabel('BED'), findsNothing);
    expect(find.bySemanticsLabel(SleepEditCopy.later('BED')), findsOneWidget);
    handle.dispose();
  });
}
