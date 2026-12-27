// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/widgets/strap_parts_card.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/strap_readiness.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_top_bar.dart';
import 'package:heliolytics/core/widgets/components/td_verdict.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/models/verdict.dart';
import 'package:heliolytics/data/models/year_trend.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/modules/trends/views/trend_metric_parts.dart';
import 'package:heliolytics/modules/trends/views/trends_view.dart';

import '../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import 'trends_recovery_fixtures.dart';

void main() {
  tearDown(resetGetx);

  testWidgets('Recovery Day shows the OpenPencil hero, contributors and baseline', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.day);

    expect(find.widgetWithText(TdTopBar, 'Trends'), findsOneWidget);
    expect(find.text('Today'), findsWidgets);
    expect(find.text('30 days'), findsNothing);
    expect(find.text('Recovery'), findsOneWidget);
    expect(find.text('Sleep'), findsOneWidget);
    expect(find.text('Stress'), findsOneWidget);
    expect(find.text('Day'), findsOneWidget);
    expect(find.text('W'), findsOneWidget);
    expect(find.text('M'), findsOneWidget);
    expect(find.text('6M'), findsOneWidget);
    expect(find.text('Y'), findsOneWidget);

    expect(find.text('TODAY · MON 30 NOV'), findsOneWidget);
    expect(find.text('78'), findsOneWidget);
    expect(find.text('%'), findsOneWidget);
    expect(find.text('Push'), findsOneWidget);
    expect(find.text('you today'), findsOneWidget);

    expect(find.text('CONTRIBUTORS'), findsOneWidget);
    expect(find.text('HRV'), findsWidgets);
    expect(find.text('71/100'), findsOneWidget);
    expect(find.text('Skin temp'), findsOneWidget);
    expect(find.text('99/100'), findsOneWidget);
    expect(find.text('Resting HR'), findsOneWidget);
    expect(find.text('86/100'), findsOneWidget);
    expect(find.text('Breathing'), findsOneWidget);
    expect(find.text('100/100'), findsOneWidget);
    expect(
      find.text('Strap measured · HRV 52 ms · RHR 54 bpm'),
      findsOneWidget,
    );

    expect(find.text('30-DAY BASELINE'), findsOneWidget);
    expect(find.text('68 avg'), findsOneWidget);
    expect(find.text('78 today'), findsOneWidget);
    expect(find.text('12 nights scored'), findsOneWidget);
  });

  testWidgets('Recovery W shows the average, chart and band counts', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.week);

    expect(find.text('AVERAGE · 7 DAYS'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('78'), findsOneWidget);
    expect(find.text('70'), findsOneWidget);
    expect(find.text('3 days off normal'), findsOneWidget);
    expect(find.text('24 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('GOOD'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('FAIR'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('LOW'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
    // The one arrow left steps the metric; the range draws none.
    expect(find.byIcon(TdIcons.chevronLeft), findsOneWidget);
  });

  testWidgets('a note that answers after the trend still shows', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.week);
    final controller = Get.find<TrendsController>();

    controller.dayNotes.value = const DayNotes(
      dayKey: '2026-11-30',
      notes: {'trends.trends-recovery.w': 'all in range'},
    );
    await tester.pump();

    expect(find.text('all in range'), findsOneWidget);
  });

  testWidgets('a range ending on a past day has no TODAY chip', (tester) async {
    await _pump(tester, TrendPeriod.week);
    final controller = Get.find<TrendsController>();
    controller.dayKey.value = '2026-11-29';
    await controller.load();
    await tester.pump();

    expect(find.text('TODAY'), findsNothing);
    expect(find.text('70'), findsOneWidget);
  });

  testWidgets('Recovery M shows the month average, chart and counts', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.month);

    expect(find.text('AVERAGE · 30 DAYS'), findsOneWidget);
    expect(find.text('78'), findsOneWidget);
    expect(find.text('68'), findsOneWidget);
    expect(find.text('15 good days'), findsOneWidget);
    expect(find.text('1 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);
    expect(find.text('15'), findsOneWidget);
    expect(find.text('14'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('Recovery 6M shows the six-month average and counts', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.sixMonths);

    expect(find.text('AVERAGE · 6 MONTHS'), findsOneWidget);
    expect(find.text('78'), findsOneWidget);
    expect(find.text('66'), findsOneWidget);
    expect(find.text('Jun'), findsOneWidget);
    expect(find.text('Nov'), findsOneWidget);
    expect(find.text('96'), findsOneWidget);
    expect(find.text('72'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
    expect(find.text('a steady climb'), findsOneWidget);
  });

  testWidgets('Recovery Y shows the year average, weeks and counts', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.year);

    expect(find.text('AVERAGE · 12 MONTHS'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('78'), findsOneWidget);
    expect(find.text('67'), findsOneWidget);
    expect(find.text('%'), findsOneWidget);
    expect(find.text('a steady year'), findsOneWidget);
    expect(find.text('1 Dec – 30 Nov'), findsOneWidget);
    expect(find.text('Dec'), findsOneWidget);
    expect(find.text('Mar'), findsOneWidget);
    expect(find.text('Jun'), findsOneWidget);
    expect(find.text('Sep'), findsOneWidget);
    expect(find.text('Nov'), findsOneWidget);
    expect(find.text('Weekly averages ran 54 to 79.'), findsOneWidget);
    expect(find.text('Good weeks'), findsOneWidget);
    expect(find.text('28'), findsOneWidget);
    expect(find.text('Fair'), findsOneWidget);
    expect(find.text('19'), findsOneWidget);
    expect(find.text('Low'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('Recovery Y with gaps shows the sparse year frame', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.year, sparse: true);

    expect(find.text('AVERAGE · 19 OF 52 WEEKS'), findsOneWidget);
    expect(find.text('65'), findsOneWidget);
    expect(find.text('a steady year'), findsOneWidget);
    expect(find.text('Weekly averages ran 54 to 77.'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('8'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
  });

  testWidgets('Recovery Y while loading shows its skeletons', (tester) async {
    await _pump(tester, TrendPeriod.year, pending: Completer());

    expect(find.text('AVERAGE · 12 MONTHS'), findsNothing);
    expect(find.text('Weekly averages ran 54 to 79.'), findsNothing);
    expect(find.byType(TrendSkeletonBars), findsOneWidget);
    expect(find.byType(BarChart), findsNothing);
    expect(find.text('Good weeks'), findsNothing);
  });

  testWidgets('Recovery Y that failed shows the banner and the empty card', (
    tester,
  ) async {
    await _pump(tester, TrendPeriod.year, error: StateError('down'));

    expect(find.text("Couldn't load"), findsOneWidget);
    expect(find.text('The last 12 months'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('AVERAGE · 12 MONTHS'), findsOneWidget);
    expect(find.text('Nothing to show.'), findsOneWidget);
    expect(find.text('check your connection'), findsOneWidget);
    expect(find.byType(BarChart), findsNothing);
  });

  testWidgets('Recovery Y from a saved copy shows the offline frame', (
    tester,
  ) async {
    await _pump(
      tester,
      TrendPeriod.year,
      connectivity: ConnectivityState()
        // 09:02 IST, whatever the test machine zone is.
        ..markSavedCopy(DateTime.utc(2026, 11, 30, 3, 32)),
    );

    expect(find.text("You're offline"), findsOneWidget);
    expect(find.text('Saved copy · 09:02'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('saved copy'), findsOneWidget);
    expect(find.text('67'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
    expect(find.byType(Opacity), findsNothing);
  });

  testWidgets('The Y tile opens the year frame for Recovery', (tester) async {
    await _pump(tester, TrendPeriod.day);

    await tester.tap(find.text('Y'));
    await tester.pumpAndSettle();

    expect(Get.find<TrendsController>().period.value, TrendPeriod.year);
    expect(find.text('AVERAGE · 12 MONTHS'), findsOneWidget);
  });

  testWidgets('Recovery Day without a baseline says only Scored', (
    tester,
  ) async {
    await _pump(
      tester,
      TrendPeriod.day,
      day: const RecoveryDaySummary(
        dayKey: recoveryDayKey,
        readiness: 78,
        verdict: Verdict.train,
        status: ReadinessStatus.scored,
      ),
    );

    expect(find.text('Scored'), findsOneWidget);
  });

  testWidgets('Recovery Day names every low part without overflowing', (
    tester,
  ) async {
    await _pump(
      tester,
      TrendPeriod.day,
      width: 520,
      day: const RecoveryDaySummary(
        dayKey: recoveryDayKey,
        readiness: 31,
        verdict: Verdict.rest,
        status: ReadinessStatus.scored,
        nightsScored: 28,
        strapReadiness: StrapReadiness(
          dayKey: recoveryDayKey,
          score: 31,
          holdingBack: [
            'hrv',
            'skinTemp',
            'restingHr',
            'breathing',
            'somethingNew',
          ],
        ),
      ),
    );

    expect(
      find.text(
        '28 nights scored · HRV score low · Skin temp score low · '
        'Resting HR score low · Breathing score low',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the low parts wrap in full on a narrow phone at large text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(
      tester,
      TrendPeriod.day,
      width: 320,
      day: const RecoveryDaySummary(
        dayKey: recoveryDayKey,
        readiness: 31,
        verdict: Verdict.rest,
        status: ReadinessStatus.scored,
        nightsScored: 28,
        strapReadiness: StrapReadiness(
          dayKey: recoveryDayKey,
          score: 31,
          holdingBack: ['hrv', 'skinTemp', 'restingHr', 'breathing'],
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    final words = find.textContaining('28 nights scored');
    expect(tester.getRect(words).right, lessThanOrEqualTo(320));
    final paragraph = tester.renderObject<RenderParagraph>(words);
    expect(paragraph.didExceedMaxLines, isFalse);
    expect(paragraph.size.height, greaterThan(paragraph.preferredLineHeight));
  });

  testWidgets('Recovery Day points an Easy verdict down', (tester) async {
    await _pump(
      tester,
      TrendPeriod.day,
      day: const RecoveryDaySummary(
        dayKey: recoveryDayKey,
        readiness: 36,
        verdict: Verdict.easy,
        status: ReadinessStatus.scored,
      ),
    );

    final chip = tester.widget<TdVerdict>(find.byType(TdVerdict));
    expect(chip.label, 'Easy');
    expect(chip.icon, TdIcons.arrowDownRight);
  });

  testWidgets('Recovery Day has no strap card without a strap score', (
    tester,
  ) async {
    await _pump(
      tester,
      TrendPeriod.day,
      day: const RecoveryDaySummary(dayKey: recoveryDayKey),
    );

    expect(find.byType(StrapPartsCard), findsNothing);
  });

  testWidgets('Recovery Day shows the strap parts', (tester) async {
    await _pump(
      tester,
      TrendPeriod.day,
      day: const RecoveryDaySummary(
        dayKey: recoveryDayKey,
        readiness: 87,
        strapReadiness: StrapReadiness(dayKey: recoveryDayKey, score: 87),
      ),
    );
    expect(find.byType(StrapPartsCard), findsOneWidget);
  });

  testWidgets('Recovery Day renders in the dark theme', (tester) async {
    await _pump(tester, TrendPeriod.day, mode: TdMode.dark);

    expect(find.text('TODAY · MON 30 NOV'), findsOneWidget);
    expect(find.text('Push'), findsOneWidget);
    expect(find.text('12 nights scored'), findsOneWidget);
  });
}

Future<void> _pump(
  WidgetTester tester,
  TrendPeriod period, {
  TdMode mode = TdMode.light,
  bool sparse = false,
  Object? error,
  Completer<YearTrendSummary>? pending,
  ConnectivityState? connectivity,
  RecoveryDaySummary? day,
  double width = 800,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 900);
  addTearDown(tester.view.reset);

  recoveryController(
    period,
    sparse: sparse,
    yearError: error,
    yearPending: pending,
    connectivity: connectivity,
    day: day,
  );
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: themed(mode, TdDayState.on, const TrendsView()),
    ),
  );
  await tester.pumpAndSettle();
}
