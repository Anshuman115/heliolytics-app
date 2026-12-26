// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/steps.dart';
import 'package:heliolytics/modules/health_metrics/controllers/steps_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/modules/health_metrics/views/steps_view.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

class _MockShell extends Mock
    with HealthTestLifecycle
    implements ShellNavController {}

double _barHeight(WidgetTester tester, int index) =>
    tester.getSize(find.byKey(MetricRangeBarsCard.barKey(index))).height;

Finder _switcherIcon(IconData icon) => find.descendant(
  of: find.byType(MetricSwitcher),
  matching: find.byIcon(icon),
);

Future<StepsController> _pump(
  WidgetTester tester,
  StepsFixture fixture, {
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
        child: themed(mode, TdDayState.on, const StepsView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

DateTime _laterDay() => healthIstOn('2026-12-05', 9, 0);

void main() {
  testWidgets('a past day has a usual count, not one by now', (tester) async {
    await _pump(tester, StepsFixture.hourlyBars()..now = _laterDay);

    expect(find.text('Usual 6,100'), findsOneWidget);
    expect(find.textContaining('by now'), findsNothing);
  });

  testWidgets('an empty past day is not called today', (tester) async {
    await _pump(tester, StepsFixture.noSteps()..now = _laterDay);

    expect(find.text('STEPS'), findsOneWidget);
    expect(find.textContaining('TODAY'), findsNothing);
  });

  testWidgets('just short of the goal counts the steps to go', (tester) async {
    await _pump(tester, StepsFixture.hourlyBars(steps: 9970));

    expect(find.text('30 steps to go'), findsOneWidget);
    expect(find.textContaining('% of goal'), findsNothing);
  });

  testWidgets('past the goal keeps the share and says by how much', (
    tester,
  ) async {
    await _pump(tester, StepsFixture.hourlyBars(steps: 13240));

    expect(find.text('132% of goal'), findsOneWidget);
    expect(find.text('3,240 steps above goal'), findsOneWidget);
  });

  setUpAll(() async {
    await loadOpenPencilFonts();
    registerFallbackValue(NavTab.today);
  });
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: a day ahead draws the bars and the usual tick', (
      tester,
    ) async {
      await _pump(tester, StepsFixture.hourlyBars(), mode: mode);

      expect(find.text('STEPS \u00b7 BY 15:10'), findsOneWidget);
      expect(find.text('\u2039 MON 30 NOV \u203A'), findsOneWidget);
      expect(find.text('7,480'), findsOneWidget);
      expect(find.text('Ahead'), findsOneWidget);
      expect(find.byIcon(TdIcons.trendingUp), findsOneWidget);
      expect(find.text('BY THE HOUR'), findsOneWidget);
      expect(find.text('Goal 10,000'), findsOneWidget);
      expect(find.text('Usual by now 6,100'), findsOneWidget);
      expect(find.text('75% of goal'), findsOneWidget);
      expect(find.text('ahead of usual'), findsOneWidget);
      expect(find.text('Met'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);
      expect(find.text('Today'), findsWidgets);
      expect(find.text('30 days'), findsNothing);
    });

    testWidgets('${mode.name}: without a usual count no chip judges the day', (
      tester,
    ) async {
      final controller = await _pump(
        tester,
        StepsFixture.hourlyBars(),
        mode: mode,
      );
      controller.steps.value = const StepsDay(
        dayKey: healthDayKey,
        hourly: [0, 0, 0, 0, 0, 0, 120],
        goal: 10000,
      );
      await tester.pumpAndSettle();

      expect(find.text('BY THE HOUR'), findsOneWidget);
      expect(find.text('Ahead'), findsNothing);
      expect(find.text('Behind usual'), findsNothing);
      expect(find.textContaining('Usual'), findsNothing);
    });

    testWidgets('${mode.name}: a met goal names the time', (tester) async {
      await _pump(tester, StepsFixture.goalMet(), mode: mode);

      expect(find.text('11,240'), findsOneWidget);
      expect(find.text('Goal met'), findsOneWidget);
      expect(find.byIcon(TdIcons.check), findsOneWidget);
      expect(find.text('Met at 18:32'), findsOneWidget);
      expect(find.text('112% of goal'), findsOneWidget);
      expect(find.text('an easy win'), findsOneWidget);
    });

    testWidgets('${mode.name}: a day behind usual says so', (tester) async {
      await _pump(tester, StepsFixture.behindUsual(), mode: mode);

      expect(find.text('2,860'), findsOneWidget);
      expect(find.text('Behind usual'), findsOneWidget);
      expect(find.byIcon(TdIcons.trendingDown), findsOneWidget);
      expect(find.text('29% of goal'), findsOneWidget);
      expect(find.text('a short walk helps'), findsOneWidget);
    });

    testWidgets('${mode.name}: no steps draws the empty page', (tester) async {
      await _pump(tester, StepsFixture.noSteps(), mode: mode);

      expect(find.text('STEPS \u00b7 TODAY'), findsOneWidget);
      expect(find.text('No steps'), findsOneWidget);
      expect(find.byIcon(TdIcons.footprints), findsOneWidget);
      expect(find.text('No steps recorded'), findsOneWidget);
      expect(find.text('Wear the strap to count them.'), findsOneWidget);
      expect(find.text('strap off today?'), findsOneWidget);
      expect(find.text('BY THE HOUR'), findsNothing);
    });

    testWidgets('${mode.name}: the failure notice offers a retry', (
      tester,
    ) async {
      final fixture = StepsFixture.failed();
      await _pump(tester, fixture, mode: mode);

      expect(find.text('Steps unavailable'), findsOneWidget);
      expect(find.text('No answer from the cloud'), findsOneWidget);
      expect(find.text('Nothing to show'), findsOneWidget);
      expect(find.text('cloud is quiet'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pump();
    });

    testWidgets('${mode.name}: the saved copy says when it was saved', (
      tester,
    ) async {
      await _pump(tester, StepsFixture.offline(), mode: mode);

      expect(find.text("You're offline"), findsOneWidget);
      expect(find.text('Showing the 09:40 sync'), findsOneWidget);
      expect(find.text('STEPS \u00b7 AT 09:40'), findsOneWidget);
      expect(find.text('last seen 09:40'), findsOneWidget);
      expect(find.text('BY THE HOUR'), findsNothing);
    });
  }

  testWidgets('W draws the counted days and leaves the missing ones blank', (
    tester,
  ) async {
    final controller = await _pump(tester, StepsFixture.hourlyBars());
    controller.steps.value = healthSparseStepsDay();
    await tester.pumpAndSettle();

    await tester.tap(find.text('W'));
    await tester.pumpAndSettle();

    expect(controller.period.value, StepsPeriod.week);
    expect(find.text('STEPS \u00b7 LAST 7 DAYS'), findsOneWidget);
    expect(find.text('24 NOV \u2013 30 NOV'), findsOneWidget);
    expect(find.text('6,000'), findsOneWidget);
    expect(find.text('3 of 7 days'), findsOneWidget);
    expect(find.text('BY DAY'), findsOneWidget);
    expect(find.byKey(MetricRangeBarsCard.barKey(6)), findsOneWidget);
    expect(find.byKey(MetricRangeBarsCard.barKey(7)), findsNothing);
    // 9,000 fills the strip; the zero-step Nov 28 is a gap, not a zero bar.
    expect(_barHeight(tester, 3), MetricRangeBarsCard.chartHeight);
    expect(_barHeight(tester, 6), closeTo(86 / 3, 0.5));
    expect(_barHeight(tester, 0), MetricRangeBarsCard.gapHeight);
    expect(_barHeight(tester, 4), MetricRangeBarsCard.gapHeight);
    expect(find.text('BY THE HOUR'), findsNothing);
    expect(find.textContaining('\u2039'), findsNothing);
  });

  testWidgets('a new count of the same day fades; another period does not', (
    tester,
  ) async {
    final controller = await _pump(tester, StepsFixture.hourlyBars());

    controller.metric.value = const DayMetric(
      dayKey: healthDayKey,
      steps: 7600,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 75));
    expect(find.text('7,480'), findsOneWidget);
    expect(find.text('7,600'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('7,480'), findsNothing);

    await tester.tap(find.text('W'));
    await tester.pump();
    expect(find.text('7,600'), findsNothing);
  });

  testWidgets('M draws thirty days from the same totals', (tester) async {
    final controller = await _pump(tester, StepsFixture.hourlyBars());
    controller.steps.value = healthSparseStepsDay();
    await tester.pumpAndSettle();

    await tester.tap(find.text('M'));
    await tester.pumpAndSettle();

    expect(find.text('STEPS \u00b7 LAST 30 DAYS'), findsOneWidget);
    expect(find.text('1 NOV \u2013 30 NOV'), findsOneWidget);
    expect(find.text('7,500'), findsOneWidget);
    expect(find.text('4 of 30 days'), findsOneWidget);
    expect(find.byKey(MetricRangeBarsCard.barKey(29)), findsOneWidget);
    expect(find.byKey(MetricRangeBarsCard.barKey(30)), findsNothing);
    expect(_barHeight(tester, 19), MetricRangeBarsCard.chartHeight);
    expect(_barHeight(tester, 27), MetricRangeBarsCard.gapHeight);
  });

  testWidgets('6M and Y read the history on demand and draw weekly bars', (
    tester,
  ) async {
    final fixture = StepsFixture.hourlyBars();
    when(
      () => fixture.metrics.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer(
      (_) async => const [
        DayMetric(dayKey: '2026-06-03', steps: 4000),
        DayMetric(dayKey: '2026-11-25', steps: 6000),
        DayMetric(dayKey: '2026-11-29', steps: 8000),
      ],
    );
    await _pump(tester, fixture);
    verifyNever(
      () => fixture.metrics.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    );

    await tester.tap(find.text('6M'));
    await tester.pumpAndSettle();

    verify(
      () => fixture.metrics.fetchRange(from: '2026-06-02', to: '2026-11-30'),
    ).called(1);
    expect(find.text('STEPS \u00b7 LAST 6 MONTHS'), findsOneWidget);
    expect(find.text('2 JUN \u2013 30 NOV'), findsOneWidget);
    expect(find.text('6,000'), findsOneWidget);
    expect(find.text('3 of 182 days'), findsOneWidget);
    expect(find.text('BY WEEK'), findsOneWidget);
    expect(find.byKey(MetricRangeBarsCard.barKey(25)), findsOneWidget);
    expect(find.byKey(MetricRangeBarsCard.barKey(26)), findsNothing);
    // The latest week (7,000 a day) is the tallest; the June week is 4,000.
    expect(_barHeight(tester, 25), MetricRangeBarsCard.chartHeight);
    expect(_barHeight(tester, 0), closeTo(86 * 4 / 7, 0.5));
    expect(_barHeight(tester, 12), MetricRangeBarsCard.gapHeight);
    expect(find.text('LAST 30 DAYS'), findsNothing);

    await tester.tap(find.text('Y'));
    await tester.pumpAndSettle();

    verify(
      () => fixture.metrics.fetchRange(from: '2025-12-02', to: '2026-11-30'),
    ).called(1);
    expect(find.text('STEPS \u00b7 LAST 12 MONTHS'), findsOneWidget);
    expect(find.text('DEC 2025 \u2013 NOV 2026'), findsOneWidget);
    expect(find.byKey(MetricRangeBarsCard.barKey(51)), findsOneWidget);
  });

  testWidgets('a failed 6M read says so and a retry draws the range', (
    tester,
  ) async {
    final fixture = StepsFixture.hourlyBars();
    var calls = 0;
    when(
      () => fixture.metrics.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async {
      if (calls++ == 0) throw Exception('down');
      return const [DayMetric(dayKey: '2026-11-29', steps: 8000)];
    });
    await _pump(tester, fixture);

    await tester.tap(find.text('6M'));
    await tester.pumpAndSettle();
    expect(find.text('Steps unavailable'), findsOneWidget);
    expect(find.byKey(MetricRangeBarsCard.barKey(0)), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('8,000'), findsOneWidget);
    expect(find.text('1 of 182 days'), findsOneWidget);
  });

  testWidgets('the date chevrons move the day and stop at today', (
    tester,
  ) async {
    final fixture = StepsFixture.hourlyBars();
    final controller = await _pump(tester, fixture);
    Finder nav() => find.textContaining('\u2039');

    final rect = tester.getRect(nav());
    await tester.tapAt(Offset(rect.left + 8, rect.center.dy));
    await tester.pumpAndSettle();
    expect(controller.dayKey.value, '2026-11-29');
    verify(() => fixture.stepsService.fetchDay('2026-11-29')).called(1);

    final movedRect = tester.getRect(nav());
    await tester.tapAt(Offset(movedRect.right - 8, movedRect.center.dy));
    await tester.pumpAndSettle();
    expect(controller.dayKey.value, '2026-11-30');

    controller.dayKey.value = todayDayKey();
    await tester.pumpAndSettle();
    clearInteractions(fixture.stepsService);
    final todayRect = tester.getRect(nav());
    await tester.tapAt(Offset(todayRect.right - 8, todayRect.center.dy));
    await tester.pumpAndSettle();
    expect(controller.dayKey.value, todayDayKey());
    verifyNever(() => fixture.stepsService.fetchDay(any()));
  });

  testWidgets('the day arrows take a 44 dp finger under the period tiles', (
    tester,
  ) async {
    final controller = StepsFixture.hourlyBars().put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: TdTapScope(
          child: themed(TdMode.light, TdDayState.on, const StepsView()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final nav = tester.getRect(find.byType(HealthMetricsDateNav));
    final hits = <double>[];
    for (var dy = -30.0; dy <= 30; dy++) {
      final before = controller.dayKey.value;
      await tester.tapAt(Offset(nav.left + 20, nav.center.dy + dy));
      await tester.pumpAndSettle();
      if (controller.dayKey.value != before) hits.add(dy);
    }
    expect(hits.last - hits.first, greaterThanOrEqualTo(44));
  });

  testWidgets('the day and its hours are read without glyphs or bare digits', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, StepsFixture.hourlyBars());

    expect(find.bySemanticsLabel('MON 30 NOV'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('[\u2039\u203A]')), findsNothing);
    expect(
      find.bySemanticsLabel(
        'steps by the hour, 00:00 to 15:10. Low 0, high 6,000 steps',
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('06'), findsNothing);
    semantics.dispose();
  });

  testWidgets('the neighbour chips and arrows open Calories and Distance for '
      'the day on screen', (tester) async {
    final shell = _MockShell();
    when(
      () => shell.open(
        any(),
        metric: any(named: 'metric'),
        dayKey: any(named: 'dayKey'),
      ),
    ).thenAnswer((_) async {});
    Get.put<ShellNavController>(shell);
    final fixture = StepsFixture.hourlyBars();
    final controller = fixture.put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const StepsView(),
        getPages: [
          GetPage<void>(
            name: Routes.healthDistance,
            page: () => Text('distance ${Get.parameters[Routes.dayKeyParam]}'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await controller.setDay('2026-11-12');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Steps'));
    await tester.pump();
    verifyNever(
      () => shell.open(
        any(),
        metric: any(named: 'metric'),
        dayKey: any(named: 'dayKey'),
      ),
    );

    await tester.tap(find.text('Calories'));
    await tester.pump();
    await tester.tap(_switcherIcon(TdIcons.chevronLeft));
    await tester.pump();
    verify(
      () => shell.open(NavTab.trends, metric: 'calories', dayKey: '2026-11-12'),
    ).called(2);

    await tester.tap(_switcherIcon(TdIcons.chevronRight));
    await tester.pumpAndSettle();
    expect(find.text('distance 2026-11-12'), findsOneWidget);
  });

  testWidgets('the loading page draws the skeletons', (tester) async {
    await _pump(tester, StepsFixture.loading());

    expect(find.byType(HealthMetricsHeroSkeleton), findsOneWidget);
    expect(find.byType(HealthMetricsChartSkeleton), findsOneWidget);
    expect(find.byType(HealthMetricsDotsSkeleton), findsOneWidget);
    expect(find.text('syncing'), findsOneWidget);
  });
}
