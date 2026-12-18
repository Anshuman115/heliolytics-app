// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_nav.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/regularity_day.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/regularity_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/app/modules/health_metrics/views/regularity_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/regularity_view.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

class _MockShell extends Mock
    with HealthTestLifecycle
    implements ShellNavController {}

double _barHeight(WidgetTester tester, int index) =>
    tester.getSize(find.byKey(MetricRangeBarsCard.barKey(index))).height;

/// A period tile; the chart's weekday letters also read `M` and `W`.
Finder _tile(String label) => find.descendant(
  of: find.byType(MetricPeriodControl),
  matching: find.text(label),
);

Finder _switcherIcon(IconData icon) => find.descendant(
  of: find.byType(MetricSwitcher),
  matching: find.byIcon(icon),
);

Future<RegularityController> _pump(
  WidgetTester tester,
  RegularityFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  final controller = fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const RegularityView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  setUpAll(() async {
    await loadOpenPencilFonts();
    registerFallbackValue(NavTab.today);
  });
  tearDown(resetGetx);

  testWidgets('Day is drawn locked and ignores a tap', (tester) async {
    final fixture = RegularityFixture.index();
    final controller = await _pump(tester, fixture);

    expect(
      find.descendant(
        of: find.byType(MetricPeriodControl),
        matching: find.byIcon(TdIcons.lock),
      ),
      findsOneWidget,
    );

    await tester.tap(_tile('Day'));
    await tester.pumpAndSettle();

    expect(controller.period.value, RegularityPeriod.week);
    expect(find.text(RegularityCopy.indexCaption), findsOneWidget);
    verifyNever(() => fixture.series.fetchYearTrend(any()));
    verifyNever(
      () => fixture.series.fetchYearTrend(any(), to: any(named: 'to')),
    );
  });

  testWidgets('M draws the real 30-night series and marks gaps', (
    tester,
  ) async {
    final controller = await _pump(tester, RegularityFixture.index());
    controller.regularity.value = const RegularityDay(
      dayKey: healthDayKey,
      index: 80,
      nightsUsed: 3,
      series30: [
        RegularityNightScore(dayKey: '2026-11-10', score: 80),
        RegularityNightScore(dayKey: '2026-11-20', score: 40),
        RegularityNightScore(dayKey: '2026-11-29', score: 60),
      ],
    );
    await tester.pumpAndSettle();

    await tester.tap(_tile('M'));
    await tester.pumpAndSettle();

    expect(controller.period.value, RegularityPeriod.month);
    expect(find.text(RegularityCopy.monthCaption), findsOneWidget);
    expect(find.text('1 NOV \u2013 30 NOV'), findsOneWidget);
    expect(find.text('60'), findsOneWidget);
    expect(find.text(RegularityCopy.nightsCount(3, 30)), findsOneWidget);
    expect(find.text(RegularityCopy.byNight), findsOneWidget);
    expect(find.byKey(MetricRangeBarsCard.barKey(29)), findsOneWidget);
    expect(find.byKey(MetricRangeBarsCard.barKey(30)), findsNothing);
    expect(_barHeight(tester, 9), MetricRangeBarsCard.chartHeight);
    expect(_barHeight(tester, 19), closeTo(43, 0.5));
    expect(_barHeight(tester, 0), MetricRangeBarsCard.gapHeight);
    expect(_barHeight(tester, 29), MetricRangeBarsCard.gapHeight);
    expect(find.text(RegularityCopy.chartCaption), findsNothing);
  });

  testWidgets('6M and Y read the yearly trend on demand and keep gaps', (
    tester,
  ) async {
    final fixture = RegularityFixture.index();
    when(
      () => fixture.series.fetchYearTrend('regularity', to: healthDayKey),
    ).thenAnswer((_) async => healthRegularityTrend(40, gaps: {20, 39}));
    final controller = await _pump(tester, fixture);
    verifyNever(
      () => fixture.series.fetchYearTrend(any(), to: any(named: 'to')),
    );

    await tester.tap(_tile('6M'));
    await tester.pumpAndSettle();

    expect(controller.period.value, RegularityPeriod.sixMonths);
    expect(find.text(RegularityCopy.sixMonthsCaption), findsOneWidget);
    expect(find.text('8 JUN \u2013 30 NOV'), findsOneWidget);
    expect(find.text('86'), findsOneWidget);
    expect(find.text(RegularityCopy.weeksCount(24, 26)), findsOneWidget);
    expect(find.text(RegularityCopy.byWeek), findsOneWidget);
    expect(find.text(RegularityCopy.dotsCaption), findsNothing);
    expect(find.byKey(MetricRangeBarsCard.barKey(25)), findsOneWidget);
    expect(find.byKey(MetricRangeBarsCard.barKey(26)), findsNothing);
    expect(_barHeight(tester, 24), MetricRangeBarsCard.chartHeight);
    expect(_barHeight(tester, 6), MetricRangeBarsCard.gapHeight);
    expect(_barHeight(tester, 25), MetricRangeBarsCard.gapHeight);

    await tester.tap(_tile('Y'));
    await tester.pumpAndSettle();

    expect(find.text(RegularityCopy.yearCaption), findsOneWidget);
    expect(find.text(RegularityCopy.weeksCount(38, 40)), findsOneWidget);
    expect(find.byKey(MetricRangeBarsCard.barKey(39)), findsOneWidget);
    verify(
      () => fixture.series.fetchYearTrend('regularity', to: healthDayKey),
    ).called(1);

    await tester.tap(_tile('W'));
    await tester.pumpAndSettle();

    expect(find.text(RegularityCopy.indexCaption), findsOneWidget);
    expect(find.text(RegularityCopy.dotsCaption), findsOneWidget);
  });

  testWidgets('a failed trend read shows the notice and a retry recovers', (
    tester,
  ) async {
    final fixture = RegularityFixture.index();
    var calls = 0;
    when(
      () => fixture.series.fetchYearTrend('regularity', to: healthDayKey),
    ).thenAnswer((_) async {
      if (calls++ == 0) throw Exception('down');
      return healthRegularityTrend(30);
    });
    await _pump(tester, fixture);

    await tester.tap(_tile('Y'));
    await tester.pumpAndSettle();
    expect(find.text(RegularityCopy.unavailable), findsOneWidget);
    expect(find.byKey(MetricRangeBarsCard.barKey(0)), findsNothing);

    await tester.tap(find.text(HealthMetricsCopy.retry));
    await tester.pumpAndSettle();
    expect(find.text(RegularityCopy.yearCaption), findsOneWidget);
    expect(find.text(RegularityCopy.weeksCount(30, 30)), findsOneWidget);
  });

  testWidgets('the neighbour chips and arrows open Sleep and Stress for the '
      'day on screen', (tester) async {
    final shell = _MockShell();
    when(
      () => shell.open(
        any(),
        metric: any(named: 'metric'),
        dayKey: any(named: 'dayKey'),
      ),
    ).thenAnswer((_) async {});
    Get.put<ShellNavController>(shell);
    await _pump(tester, RegularityFixture.index());

    await tester.tap(find.text(RegularityCopy.switcherRegularity));
    await tester.pump();
    verifyNever(
      () => shell.open(
        any(),
        metric: any(named: 'metric'),
        dayKey: any(named: 'dayKey'),
      ),
    );

    await tester.tap(find.text(RegularityCopy.switcherSleep));
    await tester.tap(_switcherIcon(TdIcons.chevronLeft));
    await tester.tap(find.text(RegularityCopy.switcherStress));
    await tester.tap(_switcherIcon(TdIcons.chevronRight));
    await tester.pump();

    verify(
      () => shell.open(NavTab.trends, metric: 'sleep', dayKey: healthDayKey),
    ).called(2);
    verify(
      () => shell.open(NavTab.trends, metric: 'stress', dayKey: healthDayKey),
    ).called(2);
  });

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: a scored day draws the index and the nights', (
      tester,
    ) async {
      await _pump(tester, RegularityFixture.index(), mode: mode);

      expect(find.text(RegularityCopy.indexCaption), findsOneWidget);
      expect(find.text('84'), findsOneWidget);
      expect(find.text(RegularityCopy.unit), findsOneWidget);
      expect(find.text(RegularityCopy.bandRegular), findsOneWidget);
      expect(find.text(RegularityCopy.chartCaption), findsOneWidget);
      expect(find.text(RegularityCopy.legendUsual), findsOneWidget);
      expect(find.text(RegularityCopy.asleepBy('23:05')), findsOneWidget);
      expect(find.text(RegularityCopy.upAt('06:50')), findsOneWidget);
      expect(find.text(RegularityCopy.dotsCaption), findsOneWidget);
      expect(find.text(RegularityCopy.bandFair), findsOneWidget);
      expect(find.text(RegularityCopy.bandIrregular), findsOneWidget);
      for (final hour in RegularityCopy.axisHours) {
        expect(find.text(hour), findsOneWidget);
      }
      expect(find.text('steady bedtimes'), findsOneWidget);
      expect(find.text(HealthMetricsCopy.statusThirtyDays), findsOneWidget);
    });

    testWidgets('${mode.name}: a low index draws no hero judgement', (
      tester,
    ) async {
      await _pump(tester, RegularityFixture.irregular(), mode: mode);

      expect(find.text('41'), findsOneWidget);
      expect(find.text(RegularityCopy.bandIrregular), findsOneWidget);
      expect(find.byIcon(TdIcons.shuffle), findsNothing);
      expect(find.text('bedtime moved 3h'), findsOneWidget);
    });

    testWidgets('${mode.name}: three nights draws the learning card', (
      tester,
    ) async {
      await _pump(tester, RegularityFixture.notEnoughNights(), mode: mode);

      expect(find.text('84'), findsNothing);
      expect(find.text(RegularityCopy.nightsCount(3, 5)), findsOneWidget);
      expect(find.text(RegularityCopy.needsNights(5)), findsOneWidget);
      expect(find.byIcon(TdIcons.moon), findsWidgets);
      expect(find.text(HealthMetricsCopy.statusLearning), findsOneWidget);
    });

    testWidgets(
      '${mode.name}: enough nights without an index draws an em dash',
      (tester) async {
        final controller = await _pump(
          tester,
          RegularityFixture.index(),
          mode: mode,
        );

        controller.regularity.value = const RegularityDay(
          dayKey: healthDayKey,
          nightsUsed: 28,
          minNights: 5,
          usual: RegularityUsual(onset: '23:05', wake: '06:50'),
        );
        await tester.pumpAndSettle();

        expect(find.text(HealthMetricsCopy.dash), findsOneWidget);
        expect(find.text(RegularityCopy.needsNights(5)), findsNothing);
        expect(find.text(RegularityCopy.asleepBy('23:05')), findsOneWidget);
        expect(find.text(RegularityCopy.upAt('06:50')), findsOneWidget);
        expect(find.text(HealthMetricsCopy.statusThirtyDays), findsOneWidget);
      },
    );

    testWidgets('${mode.name}: a failed read shows the notice and a retry', (
      tester,
    ) async {
      await _pump(tester, RegularityFixture.failed(), mode: mode);

      expect(find.text(RegularityCopy.unavailable), findsOneWidget);
      expect(find.text(HealthMetricsCopy.noAnswer), findsOneWidget);
      expect(find.text(HealthMetricsCopy.nothingToShow), findsOneWidget);
      expect(find.text(RegularityCopy.indexCaption), findsNothing);
    });

    testWidgets('${mode.name}: the saved copy keeps the frame and dims it', (
      tester,
    ) async {
      await _pump(tester, RegularityFixture.offline(), mode: mode);

      expect(find.text(HealthMetricsCopy.offlineTitle), findsOneWidget);
      expect(find.text(HealthMetricsCopy.showingSync('09:40')), findsOneWidget);
      expect(find.text('84'), findsOneWidget);
      expect(find.byType(Opacity), findsWidgets);
    });

    testWidgets('${mode.name}: a pending read draws the skeletons', (
      tester,
    ) async {
      await _pump(tester, RegularityFixture.loading(), mode: mode);

      expect(find.text(HealthMetricsCopy.statusSyncing), findsOneWidget);
      expect(find.text('84'), findsNothing);
      expect(find.text(RegularityCopy.indexCaption), findsNothing);
    });
  }
}
