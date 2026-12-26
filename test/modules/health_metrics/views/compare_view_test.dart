// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_dot.dart';
import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/compare_series.dart';
import 'package:heliolytics/data/models/regularity_day.dart';
import 'package:heliolytics/modules/health_metrics/controllers/compare_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/compare_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/compare_parts.dart';
import 'package:heliolytics/modules/health_metrics/views/compare_view.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<CompareController> _pump(
  WidgetTester tester,
  CompareFixture fixture, {
  TdMode mode = TdMode.light,
  Size size = const Size(360, 760),
}) async {
  final controller = fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: size,
        child: themeWithoutMaterial(mode, TdDayState.on, const CompareView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

Finder _inSheet(String text) => find.descendant(
  of: find.byType(ComparePickerSheet),
  matching: find.text(text),
);

Widget _chart(TdMode mode, TdDayState state, List<CompareDay> days) =>
    MaterialApp(
      home: Center(
        child: SizedBox(
          width: 320,
          child: themed(
            mode,
            state,
            CompareChartCard(
              days: days,
              axis: _axis,
              first: 'hrv',
              second: 'sleepScore',
            ),
          ),
        ),
      ),
    );

const _axis = [
  '2026-11-25',
  '2026-11-26',
  '2026-11-27',
  '2026-11-28',
  '2026-11-29',
  '2026-11-30',
];

CompareChartPainter _painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<CompareChartPainter>()
    .single;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a changed day tone repaints the second line', (tester) async {
    const days = [
      CompareDay(dayKey: '2026-11-29', a: 50, b: 70),
      CompareDay(dayKey: '2026-11-30', a: 52, b: 74),
    ];
    for (final mode in TdMode.values) {
      await tester.pumpWidget(_chart(mode, TdDayState.on, days));
      final before = _painter(tester);
      await tester.pumpWidget(_chart(mode, TdDayState.off, days));
      await tester.pumpAndSettle();
      final after = _painter(tester);

      expect(after.accent, TdColors.of(mode, TdDayState.off).acx);
      expect(after.shouldRepaint(before), isTrue);
      await tester.pumpWidget(_chart(mode, TdDayState.off, [...days]));
      expect(_painter(tester).shouldRepaint(after), isFalse);
    }
  });

  testWidgets('each line breaks on its own missing days and keeps its range', (
    tester,
  ) async {
    await tester.pumpWidget(
      _chart(TdMode.light, TdDayState.on, const [
        CompareDay(dayKey: '2026-11-25', a: 40, b: 60),
        CompareDay(dayKey: '2026-11-26', b: 66),
        CompareDay(dayKey: '2026-11-27', a: 50),
        CompareDay(dayKey: '2026-11-29', a: 56, b: 80),
        CompareDay(dayKey: '2026-11-30', a: 58, b: 81),
      ]),
    );

    final painter = _painter(tester);
    expect(painter.first, const [40, null, 50, null, 56, 58]);
    expect(painter.second, const [60, 66, null, null, 80, 81]);
    expect(find.text('HRV 40–58 ms'), findsOneWidget);
    expect(find.text('Sleep score 60–81'), findsOneWidget);
    // The middle date of six days is the third.
    expect(find.text('27 NOV'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('2 of 6 without a reading')),
      findsOneWidget,
    );
  });

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: text at 1.6 fits a 320 dp phone', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(
        tester,
        CompareFixture.overlaid(),
        mode: mode,
        size: const Size(320, 760),
      );
      expect(tester.takeException(), isNull);
    });
  }

  setUpAll(() async {
    await loadOpenPencilFonts();
    registerFallbackValue(CompareRange.month);
  });
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: the overlaid chart draws the count and link', (
      tester,
    ) async {
      await _pump(tester, CompareFixture.overlaid(), mode: mode);

      expect(find.text(CompareCopy.title), findsOneWidget);
      expect(find.text(CompareCopy.heroCaption), findsOneWidget);
      expect(find.text('23'), findsOneWidget);
      expect(find.text('/30'), findsOneWidget);
      expect(find.text(CompareCopy.chartCaption), findsOneWidget);
      // Each line names its own lowest and highest value.
      expect(find.text('HRV 32–56 ms'), findsOneWidget);
      expect(find.text('Sleep score 52–72'), findsOneWidget);
      expect(find.text('1 NOV'), findsOneWidget);
      expect(find.text('15 NOV'), findsOneWidget);
      expect(find.text('30 NOV'), findsOneWidget);
      expect(find.text('often move together'), findsOneWidget);
      expect(find.text(CompareCopy.legendTogether), findsOneWidget);
      // The dots card draws thirty day dots and its three legend keys.
      expect(find.byType(TdDot), findsNWidgets(33));
    });
  }

  testWidgets('the right pill opens the picker sheet with the day readings', (
    tester,
  ) async {
    final controller = await _pump(tester, CompareFixture.overlaid());

    await tester.tap(find.text('Sleep'));
    await tester.pumpAndSettle();

    expect(controller.pickerSide.value, CompareSide.second);
    expect(find.text(CompareCopy.pickerCaption('HRV')), findsOneWidget);
    expect(find.text(CompareCopy.pickHeading), findsOneWidget);
    expect(
      DefaultTextStyle.of(
        tester.element(
          find.descendant(
            of: find.byType(ComparePickerSheet),
            matching: find.text(CompareCopy.pickHeading),
          ),
        ),
      ).style.decoration,
      anyOf(isNull, TextDecoration.none),
    );
    expect(find.text(CompareCopy.searchHint), findsOneWidget);
    for (final name in const [
      'Sleep',
      'Resting HR',
      'Stress',
      'Steps',
      'Regularity',
    ]) {
      expect(
        find.descendant(
          of: find.byType(ComparePickerSheet),
          matching: find.text(name),
        ),
        findsOneWidget,
      );
    }
    expect(find.text('Energy'), findsNothing);
    expect(find.text('54 bpm'), findsOneWidget);
    expect(find.text('11,240'), findsOneWidget);
    expect(find.text('84'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ComparePickerSheet),
        matching: find.text(CompareCopy.compareButton),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Resting HR'));
    await tester.pumpAndSettle();

    expect(controller.metricA.value, 'hrv');
    expect(controller.metricB.value, 'restingHr');
    expect(find.text(CompareCopy.pickHeading), findsNothing);
  });

  testWidgets(
    'the left pill edits the first metric and leaves out the second',
    (tester) async {
      final fixture = CompareFixture.overlaid();
      final controller = await _pump(tester, fixture);

      await tester.tap(find.text('HRV'));
      await tester.pumpAndSettle();

      expect(controller.pickerSide.value, CompareSide.first);
      expect(find.text(CompareCopy.pickerCaption('Sleep')), findsOneWidget);
      expect(_inSheet('Sleep'), findsNothing);
      expect(_inSheet('HRV'), findsOneWidget);
      expect(_inSheet('VO2 max'), findsNothing);
      expect(_inSheet('Recovery time'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(ComparePickerSheet),
          matching: find.byIcon(TdIcons.check),
        ),
        findsOneWidget,
      );

      await tester.tap(_inSheet('Steps'));
      await tester.pumpAndSettle();

      expect(controller.metricA.value, 'steps');
      expect(controller.metricB.value, 'sleepScore');
      expect(find.text(CompareCopy.pickHeading), findsNothing);
      verify(
        () => fixture.metricSeries.fetchCompare(
          metricA: 'steps',
          metricB: 'sleepScore',
          range: CompareRange.month,
        ),
      ).called(1);
    },
  );

  testWidgets('the right pill offers HRV when it is not the first metric', (
    tester,
  ) async {
    final fixture = CompareFixture.overlaid(metricA: 'steps');
    final controller = await _pump(tester, fixture);

    await tester.tap(find.text('Sleep'));
    await tester.pumpAndSettle();

    expect(_inSheet('Steps'), findsNothing);
    expect(_inSheet('Recovery time'), findsNothing);
    await tester.ensureVisible(_inSheet('HRV'));
    await tester.tap(_inSheet('HRV'));
    await tester.pumpAndSettle();

    expect(controller.metricA.value, 'steps');
    expect(controller.metricB.value, 'hrv');
    verify(
      () => fixture.metricSeries.fetchCompare(
        metricA: 'steps',
        metricB: 'hrv',
        range: CompareRange.month,
      ),
    ).called(1);
  });

  testWidgets('a swap changes what each pill offers', (tester) async {
    await _pump(tester, CompareFixture.overlaid());

    await tester.tap(find.byIcon(TdIcons.arrowLeftRight));
    await tester.pumpAndSettle();

    // Sleep is the first metric now and HRV the second.
    await tester.tap(find.text('HRV'));
    await tester.pumpAndSettle();

    expect(find.text(CompareCopy.pickerCaption('Sleep')), findsOneWidget);
    expect(_inSheet('Sleep'), findsNothing);
    expect(_inSheet('HRV'), findsOneWidget);

    await tester.tap(find.byIcon(TdIcons.x));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sleep'));
    await tester.pumpAndSettle();

    expect(find.text(CompareCopy.pickerCaption('HRV')), findsOneWidget);
    expect(_inSheet('HRV'), findsNothing);
    expect(_inSheet('Sleep'), findsOneWidget);
  });

  for (final side in CompareSide.values) {
    testWidgets(
      'the ${side.name} sheet closes without a read on its own choice',
      (tester) async {
        final fixture = CompareFixture.overlaid();
        final controller = await _pump(tester, fixture);
        final pill = side == CompareSide.first ? 'HRV' : 'Sleep';

        await tester.tap(find.text(pill));
        await tester.pumpAndSettle();
        await tester.tap(_inSheet(CompareCopy.compareButton));
        await tester.pumpAndSettle();

        expect(find.text(CompareCopy.pickHeading), findsNothing);
        expect(controller.metricA.value, 'hrv');
        expect(controller.metricB.value, 'sleepScore');

        await tester.tap(find.text(pill));
        await tester.pumpAndSettle();
        await tester.tap(_inSheet(pill));
        await tester.pumpAndSettle();

        expect(find.text(CompareCopy.pickHeading), findsNothing);
        verify(
          () => fixture.metricSeries.fetchCompare(
            metricA: any(named: 'metricA'),
            metricB: any(named: 'metricB'),
            range: any(named: 'range'),
          ),
        ).called(1);
      },
    );
  }

  for (final (tile, days) in const [
    ('W', 7),
    ('M', 30),
    ('6M', 180),
    ('Y', 365),
  ]) {
    testWidgets('the $tile tile labels the history $days days', (tester) async {
      final controller = await _pump(tester, CompareFixture.overlaid());

      await tester.tap(find.text(tile));
      await tester.pumpAndSettle();

      expect(controller.range.value.days, days);
      expect(find.text('LAST $days DAYS'), findsOneWidget);
      // The dots card draws one dot per day and its three legend keys.
      expect(find.byType(TdDot), findsNWidgets(days + 3));
    });
  }

  testWidgets('the page scrolls on a short screen instead of overflowing', (
    tester,
  ) async {
    final controller = await _pump(
      tester,
      CompareFixture.overlaid(),
      size: const Size(360, 480),
    );

    await controller.setRange(CompareRange.year);
    await tester.pumpAndSettle();

    final page = find.byType(Scrollable).first;
    expect(
      tester.state<ScrollableState>(page).position.maxScrollExtent,
      greaterThan(0),
    );
    await tester.scrollUntilVisible(find.byType(TdNav), 300, scrollable: page);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'the picker rows scroll on a short screen instead of overflowing',
    (tester) async {
      final controller = await _pump(
        tester,
        CompareFixture.overlaid(),
        size: const Size(360, 400),
      );

      await tester.tap(find.text('HRV'));
      await tester.pumpAndSettle();

      final rows = find.descendant(
        of: find.descendant(
          of: find.byType(ComparePickerSheet),
          matching: find.byType(SingleChildScrollView),
        ),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        _inSheet('Regularity'),
        50,
        scrollable: rows,
      );
      expect(tester.takeException(), isNull);

      await tester.tap(_inSheet('Regularity'));
      await tester.pumpAndSettle();

      expect(controller.metricA.value, 'regularity');
    },
  );

  testWidgets(
    'the picker does not offer Recovery time while the server has no values',
    (tester) async {
      await _pump(tester, CompareFixture.recoveryTime());

      await tester.tap(find.text('Sleep'));
      await tester.pumpAndSettle();

      expect(find.byType(ComparePickerSheet), findsOneWidget);
      expect(_inSheet('Recovery time'), findsNothing);

      await tester.tap(find.byIcon(TdIcons.x));
      await tester.pumpAndSettle();
      await tester.tap(find.text('HRV'));
      await tester.pumpAndSettle();

      expect(_inSheet('Recovery time'), findsNothing);
    },
  );

  testWidgets(
    'Recovery time as the second metric shows the count, some link and mixed rings',
    (tester) async {
      final fixture = CompareFixture.recoveryTime();
      final controller = await _pump(tester, fixture);

      await controller.pick(CompareSide.second, 'recoveryTime');
      await tester.pumpAndSettle();

      expect(controller.metricB.value, 'recoveryTime');
      expect(find.text('9'), findsOneWidget);
      expect(find.text('/30'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^Recovery \d.* h$')), findsOneWidget);
      expect(find.textContaining(RegExp(r'^HRV \d.* ms$')), findsOneWidget);
      expect(find.text('sometimes together'), findsOneWidget);
      // 17 no-workout dots plus the legend key ring as Mixed.
      final dots = tester.widgetList<TdDot>(find.byType(TdDot));
      expect(dots.where((dot) => dot.kind == DotKind.fair), hasLength(18));
    },
  );

  testWidgets('the picker search hides the rows it does not match', (
    tester,
  ) async {
    await _pump(tester, CompareFixture.overlaid());

    await tester.tap(find.text('HRV'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'steps');
    await tester.pumpAndSettle();

    expect(find.text('Steps'), findsOneWidget);
    expect(find.text('Resting HR'), findsNothing);
    expect(find.text('Regularity'), findsNothing);
  });

  testWidgets('the close button shuts the sheet', (tester) async {
    await _pump(tester, CompareFixture.overlaid());

    await tester.tap(find.text('HRV'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(TdIcons.x));
    await tester.pumpAndSettle();

    expect(find.text(CompareCopy.pickHeading), findsNothing);
  });

  test('the line names how often the pair moves together', () {
    expect(CompareCopy.togetherNote(0.6), 'often move together');
    expect(CompareCopy.togetherNote(0.59), 'sometimes together');
    expect(CompareCopy.togetherNote(0.3), 'sometimes together');
    expect(CompareCopy.togetherNote(0.29), 'rarely together');
    expect(CompareCopy.togetherNote(null), isNull);
  });

  test('only VO2 max explains a pair with no shared day', () {
    expect(CompareCopy.noOverlapNote('hrv', 'steps'), isNull);
    expect(CompareCopy.noOverlapNote('vo2max', 'hrv'), isNotNull);
  });

  testWidgets('a pair with no shared day asks for a longer range', (
    tester,
  ) async {
    final fixture = CompareFixture.noOverlap();
    await _pump(tester, fixture);

    expect(find.text(CompareCopy.noOverlap), findsOneWidget);
    expect(find.text(CompareCopy.noDaysWithBoth), findsOneWidget);
    expect(find.text(CompareCopy.tryLongerRange), findsOneWidget);
    expect(find.text(CompareCopy.legendOneOnly), findsOneWidget);
    expect(find.text('VO2 needs a workout'), findsOneWidget);

    await tester.tap(find.text(CompareCopy.showSixMonths));
    await tester.pumpAndSettle();

    verify(
      () => fixture.metricSeries.fetchCompare(
        metricA: 'hrv',
        metricB: 'vo2max',
        range: CompareRange.sixMonths,
      ),
    ).called(1);
  });

  testWidgets(
    'the picker opens with no overlap and picks a new second metric',
    (tester) async {
      final fixture = CompareFixture.noOverlap();
      final controller = await _pump(tester, fixture);

      await tester.tap(find.text('VO2 max'));
      await tester.pumpAndSettle();

      expect(find.text(CompareCopy.pickHeading), findsOneWidget);
      expect(find.text(CompareCopy.pickerCaption('HRV')), findsOneWidget);

      await tester.tap(find.text('Steps'));
      await tester.pumpAndSettle();

      expect(controller.metricB.value, 'steps');
      expect(find.text(CompareCopy.pickHeading), findsNothing);
      verify(
        () => fixture.metricSeries.fetchCompare(
          metricA: 'hrv',
          metricB: 'steps',
          range: CompareRange.month,
        ),
      ).called(1);
    },
  );

  testWidgets(
    'a row whose preview read failed stays selectable after a range change',
    (tester) async {
      final fixture = CompareFixture.pickerDayFails();
      final controller = await _pump(tester, fixture);

      await tester.tap(find.text('Sleep'));
      await tester.pumpAndSettle();
      expect(find.text(HealthMetricsCopy.dash), findsWidgets);

      await controller.setRange(CompareRange.sixMonths);
      await tester.pumpAndSettle();

      expect(find.text(CompareCopy.pickHeading), findsOneWidget);
      expect(find.text(HealthMetricsCopy.dash), findsWidgets);

      await tester.tap(find.text('Steps'));
      await tester.pumpAndSettle();

      expect(controller.metricB.value, 'steps');
      verify(
        () => fixture.metricSeries.fetchCompare(
          metricA: 'hrv',
          metricB: 'steps',
          range: CompareRange.sixMonths,
        ),
      ).called(1);
    },
  );

  testWidgets('a delayed preview appears while the sheet stays open', (
    tester,
  ) async {
    final fixture = CompareFixture.overlaid();
    final controller = await _pump(tester, fixture);

    await tester.tap(find.text('HRV'));
    await tester.pumpAndSettle();

    final regularity = Completer<RegularityDay>();
    when(
      () => fixture.health.fetchRegularity(any()),
    ).thenAnswer((_) => regularity.future);

    final load = controller.setRange(CompareRange.week);
    await tester.pump();

    expect(find.text(CompareCopy.pickHeading), findsOneWidget);
    expect(find.text('84'), findsNothing);

    regularity.complete(const RegularityDay(dayKey: healthDayKey, index: 84));
    await load;
    await tester.pump();

    expect(find.text(CompareCopy.pickHeading), findsOneWidget);
    expect(find.text('84'), findsOneWidget);
  });

  testWidgets('the Day tile is locked and keeps the month', (tester) async {
    final controller = await _pump(tester, CompareFixture.overlaid());

    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();

    expect(controller.range.value, CompareRange.month);
  });

  testWidgets('a failed read draws the notice and retries', (tester) async {
    final fixture = CompareFixture.failed();
    await _pump(tester, fixture);

    expect(find.text(CompareCopy.unavailable), findsOneWidget);
    expect(find.text(HealthMetricsCopy.noAnswer), findsOneWidget);
    expect(find.text(HealthMetricsCopy.nothingToShow), findsOneWidget);
    expect(find.text(HealthMetricsCopy.cloudIsQuiet), findsOneWidget);

    await tester.tap(find.text(HealthMetricsCopy.retry));
    await tester.pumpAndSettle();

    verify(
      () => fixture.metricSeries.fetchCompare(
        metricA: 'hrv',
        metricB: 'sleepScore',
        range: CompareRange.month,
      ),
    ).called(2);
  });

  testWidgets('the saved copy names its clock', (tester) async {
    await _pump(tester, CompareFixture.offline());

    expect(find.text(HealthMetricsCopy.offlineTitle), findsOneWidget);
    expect(find.text(HealthMetricsCopy.showingSync('09:40')), findsOneWidget);
    expect(find.text('MOVED TOGETHER \u00b7 09:40'), findsOneWidget);
    expect(find.text('last seen 09:40'), findsOneWidget);
  });

  testWidgets('a pending read draws the skeleton cards', (tester) async {
    await _pump(tester, CompareFixture.loading());

    expect(find.byType(HealthMetricsHeroSkeleton), findsOneWidget);
    expect(find.byType(HealthMetricsChartSkeleton), findsOneWidget);
    expect(find.byType(HealthMetricsDotsSkeleton), findsOneWidget);
  });

  testWidgets('a null-state day draws the empty dot, not Mixed', (
    tester,
  ) async {
    final controller = await _pump(tester, CompareFixture.overlaid());
    controller.compare.value = CompareSeries(
      range: 'month',
      metrics: const ['hrv', 'sleepScore'],
      sharedDays: 30,
      series: [
        for (final (index, dayKey) in controller.axisDays.indexed)
          CompareDay(
            dayKey: dayKey,
            state: index == 10 ? null : CompareDayState.together,
          ),
      ],
    );
    await tester.pumpAndSettle();

    final dots = tester.widgetList<TdDot>(find.byType(TdDot));
    // The first three dots are the Together, Mixed and Apart legend keys.
    final dayDots = dots.skip(3).toList();
    expect(dayDots.where((dot) => dot.kind == DotKind.empty), hasLength(1));
    expect(dayDots.where((dot) => dot.kind == DotKind.fair), isEmpty);
    expect(find.text(CompareCopy.legendMixed), findsOneWidget);
  });

  testWidgets('the swap action flips the two pills', (tester) async {
    final controller = await _pump(tester, CompareFixture.overlaid());

    await tester.tap(find.byIcon(TdIcons.arrowLeftRight));
    await tester.pumpAndSettle();

    expect(controller.metricA.value, 'sleepScore');
    expect(controller.metricB.value, 'hrv');
    expect(find.text('Sleep'), findsOneWidget);
    expect(find.text('HRV'), findsOneWidget);
  });
}
