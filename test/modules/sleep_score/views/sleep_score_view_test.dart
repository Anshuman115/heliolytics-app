// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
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
  Size size = const Size(360, 760),
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  fixture.put();
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: size,
        child: themed(mode, TdDayState.on, const SleepScoreView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

TdDayState _tone(WidgetTester tester) =>
    tester.widget<DayTone>(find.byType(DayTone)).state;

void main() {
  setUpAll(loadOpenPencilFonts);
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
      expect(find.text('4 wake-ups'), findsOneWidget);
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

    testWidgets('a night the server does not have says so, not why', (
      tester,
    ) async {
      await _pump(
        tester,
        SleepScoreFixture.noScore(day: const SleepDay(dayKey: scoreDay)),
        mode: mode,
      );

      expect(find.text('Adjust times'), findsNothing);
      expect(find.text('Delete'), findsNothing);
      expect(_tone(tester), TdDayState.off);
      expect(find.text('\u2013'), findsOneWidget);
      expect(find.text('No night sleep recorded'), findsOneWidget);
      expect(find.text('No score'), findsOneWidget);
      expect(find.text('WHAT SHAPED IT'), findsOneWidget);
      expect(find.text('Time asleep'), findsOneWidget);
      expect(find.text('Staying asleep'), findsOneWidget);
      expect(find.text('no rating'), findsNWidgets(2));
      expect(find.text('No night found'), findsNWidgets(2));
      expect(find.text("Strap wasn't worn"), findsNothing);
      expect(find.byType(TdHandNote), findsNothing);
    });

    testWidgets('a known night without a score says only that', (tester) async {
      await _pump(
        tester,
        SleepScoreFixture.noScore(day: detailNight()),
        mode: mode,
      );

      expect(find.text('No score for this night'), findsOneWidget);
      expect(find.text('No score'), findsNothing);
      expect(find.text('No reading'), findsNWidgets(2));
      expect(find.text('No night sleep recorded'), findsNothing);
    });

    testWidgets('a failed look-up claims nothing about the night', (
      tester,
    ) async {
      await _pump(tester, SleepScoreFixture.noScore(), mode: mode);

      expect(find.text('No score'), findsOneWidget);
      expect(find.text('No reading'), findsNWidgets(2));
      expect(find.text('No night found'), findsNothing);
      expect(find.text('No night sleep recorded'), findsNothing);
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

  testWidgets('the strip leaves an unknown stage blank and keeps the time', (
    tester,
  ) async {
    final start = DateTime.utc(2026, 12, 2, 18);
    SleepStagePoint stage(int from, int to, int type) => SleepStagePoint(
      start: start.add(Duration(hours: from)),
      end: start.add(Duration(hours: to)),
      type: type,
    );
    await _pump(
      tester,
      SleepScoreFixture.detail(
        night: SleepDay(
          dayKey: detailDay,
          main: SleepSession(
            startedAt: start,
            endedAt: start.add(const Duration(hours: 8)),
            score: 74,
            totalMins: 480,
            deepMins: 120,
            remMins: 0,
            lightMins: 120,
            wakeMins: 0,
            stagesTruncated: false,
            stages: [stage(0, 2, 4), stage(2, 6, 99), stage(6, 8, 5)],
          ),
        ),
      ),
    );
    final colors = TdColors.of(TdMode.light, TdDayState.off);
    final bars = [
      for (final element in find.byType(DecoratedBox).evaluate())
        if ((element.widget as DecoratedBox).decoration case BoxDecoration(
          :final color,
          borderRadius: BorderRadius(topLeft: Radius(x: TdSize.rHair)),
        ))
          (color, tester.getRect(find.byWidget(element.widget))),
    ];

    expect(bars.map((bar) => bar.$1), [colors.dl, colors.dg]);
    final (light, deep) = (bars.first.$2, bars.last.$2);
    // Both last two hours of eight, with a four hour hole between them.
    expect(deep.width, closeTo(light.width, 0.001));
    expect(deep.left - light.left, closeTo((light.width + 1) * 3, 0.01));
  });

  for (final (width, scale) in [(320.0, 1.3), (320.0, 2.0), (412.0, 1.3)]) {
    testWidgets('ten hours asleep fits ${width.round()} dp at $scale text', (
      tester,
    ) async {
      await _pump(
        tester,
        SleepScoreFixture.detail(asleepMins: 600),
        size: Size(width, 760),
        textScale: scale,
      );
      Get.find<SleepScoreController>().openDetail(SleepScoreCopy.asleepKey);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final hero = tester.getRect(find.text('10h 00m'));
      expect(hero.right, lessThanOrEqualTo(width));

      Get.find<SleepScoreController>().closeDetail();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('10h 00m of 7h 30m'), findsOneWidget);
      expect(find.text('Holding back a little'), findsNWidgets(2));
    });
  }

  testWidgets('a screen reader hears the score by name', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, SleepScoreFixture.rated());

    expect(find.bySemanticsLabel('Sleep score 86'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the factors title keeps clear of a date that does not fit', (
    tester,
  ) async {
    await _pump(
      tester,
      SleepScoreFixture.rated(),
      size: const Size(320, 760),
      textScale: 2,
    );

    final title = tester.getRect(find.text(SleepScoreCopy.whatShapedIt));
    final date = find.text('Mon 30 Nov').last;
    expect(tester.getRect(date).top, greaterThanOrEqualTo(title.bottom));
    expect(tester.getRect(date).left, title.left);
    expect(
      tester.renderObject<RenderParagraph>(date).didExceedMaxLines,
      isFalse,
    );
  });

  testWidgets('a screen reader hears each rung with its range', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(
      tester,
      SleepScoreFixture.detail(),
      size: const Size(360, 1200),
    );

    expect(find.bySemanticsLabel('Helping\nunder 20m'), findsOneWidget);
    handle.dispose();
  });
}
