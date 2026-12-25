// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/sleep_score/controllers/sleep_score_controller.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_copy.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../sleep_score_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  SleepScoreFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  fixture.put();
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const SleepScoreView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

TdDayState _tone(WidgetTester tester) =>
    tester.widget<DayTone>(find.byType(DayTone)).state;

void main() {
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('the rated night draws the score and both factors', (
      tester,
    ) async {
      await _pump(tester, SleepScoreFixture.rated(), mode: mode);

      expect(_tone(tester), TdDayState.on);
      expect(find.text('Sleep score'), findsOneWidget);
      expect(find.text('86'), findsOneWidget);
      expect(find.text('Good'), findsOneWidget);
      expect(find.text('Mon 30 Nov'), findsNWidgets(2));
      expect(find.text('WHAT SHAPED IT'), findsOneWidget);
      expect(find.text('Time asleep'), findsOneWidget);
      expect(find.text('Helping'), findsOneWidget);
      expect(find.text('7h 46m of 7h 30m'), findsOneWidget);
      expect(find.text('Staying asleep'), findsOneWidget);
      expect(find.text('On track'), findsOneWidget);
      expect(find.text('25m awake after falling asleep'), findsOneWidget);
      expect(find.text('0h'), findsOneWidget);
      expect(find.text('9h'), findsOneWidget);
      expect(find.text('0m'), findsOneWidget);
      expect(find.text('60m'), findsOneWidget);
      expect(find.text('Adjust times'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
      expect(find.byIcon(TdIcons.info), findsNothing);
      expect(find.byType(TdHandNote), findsOneWidget);
    });

    testWidgets('a note that lands after the score is drawn', (tester) async {
      await _pump(tester, SleepScoreFixture.rated(), mode: mode);
      final controller = Get.find<SleepScoreController>();
      final late_ = controller.dayNotes.value;
      controller.dayNotes.value = null;
      await tester.pump();
      expect(find.byType(TdHandNote), findsNothing);

      controller.dayNotes.value = late_;
      await tester.pump();
      expect(find.byType(TdHandNote), findsOneWidget);
    });

    testWidgets('the detail opens the night and its scale', (tester) async {
      await _pump(tester, SleepScoreFixture.detail(), mode: mode);

      expect(_tone(tester), TdDayState.off);
      expect(find.text('Staying asleep'), findsOneWidget);
      expect(find.text('40m'), findsOneWidget);
      expect(find.text('Holding back a little'), findsNWidgets(2));
      expect(find.text('awake after falling asleep'), findsOneWidget);
      expect(find.text('THU 3 DEC'), findsOneWidget);
      expect(find.text('woke 4\u00d7'), findsOneWidget);
      expect(find.text('00:48'), findsOneWidget);
      expect(find.text('02:48'), findsOneWidget);
      expect(find.text('04:49'), findsOneWidget);
      expect(find.text('06:50'), findsOneWidget);
      expect(find.text('AWAKE AFTER SLEEP'), findsOneWidget);
      expect(find.text('Helping'), findsOneWidget);
      expect(find.text('On track'), findsOneWidget);
      expect(find.text('Holding back'), findsOneWidget);
      expect(find.text('under 20m'), findsOneWidget);
      expect(find.text('to 30m'), findsOneWidget);
      expect(find.text('to 45m'), findsOneWidget);
      expect(find.text('over 45m'), findsOneWidget);
      expect(find.text('fewer wakes, higher score'), findsOneWidget);
    });

    testWidgets('the wake line stays off the time asleep detail', (
      tester,
    ) async {
      await _pump(tester, SleepScoreFixture.detail(), mode: mode);
      Get.find<SleepScoreController>().openDetail(SleepScoreCopy.asleepKey);
      await tester.pump();

      expect(find.text('fewer wakes, higher score'), findsNothing);
    });

    testWidgets('loading draws the reading card and the empty grid', (
      tester,
    ) async {
      await _pump(tester, SleepScoreFixture.loading(), mode: mode);

      expect(_tone(tester), TdDayState.on);
      expect(find.text('Sleep score'), findsOneWidget);
      expect(find.text('READING THE NIGHT'), findsOneWidget);
      expect(find.text('loading'), findsOneWidget);
      expect(find.byType(TdDot), findsNWidgets(30));
      expect(find.text('86'), findsNothing);
    });

    testWidgets('a night without a score names the strap', (tester) async {
      await _pump(tester, SleepScoreFixture.noScore(), mode: mode);

      expect(find.text('Adjust times'), findsNothing);
      expect(find.text('Delete'), findsNothing);
      expect(_tone(tester), TdDayState.off);
      expect(find.text('\u2013'), findsOneWidget);
      expect(find.text("Strap wasn't worn"), findsOneWidget);
      expect(find.text('No score'), findsOneWidget);
      expect(find.text('WHAT SHAPED IT'), findsOneWidget);
      expect(find.text('Time asleep'), findsOneWidget);
      expect(find.text('Staying asleep'), findsOneWidget);
      expect(find.text('no rating'), findsNWidgets(2));
      expect(find.text('No night found'), findsNWidgets(2));
      expect(find.text('wear it tonight'), findsOneWidget);
    });

    testWidgets('a trimmed night shows the served factor values and ratings', (
      tester,
    ) async {
      await _pump(tester, SleepScoreFixture.trimmed(), mode: mode);

      expect(find.text('\u2013'), findsOneWidget);
      expect(find.text('No score'), findsOneWidget);
      expect(find.text('Time asleep'), findsOneWidget);
      expect(find.text('7h 46m of 7h 30m'), findsOneWidget);
      expect(find.text('Helping'), findsOneWidget);
      expect(find.text('Staying asleep'), findsOneWidget);
      expect(find.text('40m awake after falling asleep'), findsOneWidget);
      expect(find.text('Holding back a little'), findsOneWidget);
      expect(find.text('no rating'), findsNothing);
      expect(find.text('No night found'), findsNothing);
    });

    testWidgets('an edited night names the edit and keeps both actions', (
      tester,
    ) async {
      await _pump(tester, SleepScoreFixture.editedNight(), mode: mode);

      expect(find.text('\u2013'), findsOneWidget);
      expect(find.text('No score for an edited night'), findsOneWidget);
      expect(
        find.text(
          "Scores use the strap's own times. Use the strap's times to get it back.",
        ),
        findsOneWidget,
      );
      expect(find.text("Strap wasn't worn"), findsNothing);
      expect(find.text('7h 46m of 7h 30m'), findsOneWidget);
      expect(find.text('Adjust times'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
    });

    testWidgets('a failed read keeps the header and offers Retry', (
      tester,
    ) async {
      await _pump(tester, SleepScoreFixture.failed(), mode: mode);

      expect(_tone(tester), TdDayState.off);
      expect(find.text('Sleep score'), findsOneWidget);
      expect(find.text('Could not load'), findsOneWidget);
      expect(find.text("Sleep score didn't arrive."), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Could not load'), findsOneWidget);
    });
  }

  testWidgets('the back arrow leaves the detail for the rated night', (
    tester,
  ) async {
    await _pump(tester, SleepScoreFixture.detail());

    await tester.tap(find.byIcon(TdIcons.chevronLeft));
    await tester.pumpAndSettle();

    expect(find.text('Sleep score'), findsOneWidget);
    expect(find.text('74'), findsOneWidget);
    expect(find.text('THU 3 DEC'), findsNothing);
  });

  testWidgets('the time asleep row opens its own detail', (tester) async {
    await _pump(tester, SleepScoreFixture.rated());

    await tester.tap(find.text('Time asleep'));
    await tester.pumpAndSettle();

    final controller = Get.find<SleepScoreController>();
    expect(controller.detailFactor?.key, 'asleep');
    expect(find.text('7h 46m'), findsOneWidget);
    expect(find.text('THU 3 DEC'), findsNothing);
  });
}
