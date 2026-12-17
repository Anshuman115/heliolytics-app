// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_dot.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/compare_series.dart';
import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/compare_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/compare_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/compare_parts.dart';
import 'package:heliolytics/app/modules/health_metrics/views/compare_view.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_parts.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<CompareController> _pump(
  WidgetTester tester,
  CompareFixture fixture, {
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
        child: themeWithoutMaterial(mode, TdDayState.on, const CompareView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
      expect(find.text(CompareCopy.linkStrong), findsOneWidget);
      expect(find.text(CompareCopy.chartCaption), findsOneWidget);
      expect(find.text('HRV ms'), findsOneWidget);
      expect(find.text('Sleep score'), findsOneWidget);
      expect(find.text('NOV 1'), findsOneWidget);
      expect(find.text('NOV 15'), findsOneWidget);
      expect(find.text('NOV 30'), findsOneWidget);
      expect(find.text('often move together'), findsOneWidget);
      expect(find.text(CompareCopy.legendTogether), findsOneWidget);
      // The dots card draws thirty day dots and its three legend keys.
      expect(find.byType(TdDot), findsNWidgets(33));
    });
  }

  testWidgets('a metric pill opens the picker sheet with the day readings', (
    tester,
  ) async {
    final controller = await _pump(tester, CompareFixture.overlaid());

    await tester.tap(find.text('HRV'));
    await tester.pumpAndSettle();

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
      'Energy',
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

    expect(controller.metricB.value, 'restingHr');
    expect(find.text(CompareCopy.pickHeading), findsNothing);
  });

  testWidgets(
    'the picker does not offer Recovery time while the server has no values',
    (tester) async {
      await _pump(tester, CompareFixture.recoveryTime());

      await tester.tap(find.text('Sleep'));
      await tester.pumpAndSettle();

      expect(find.byType(ComparePickerSheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ComparePickerSheet),
          matching: find.text('Recovery time'),
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'Recovery time as the second metric shows the count, some link and mixed rings',
    (tester) async {
      final fixture = CompareFixture.recoveryTime();
      final controller = await _pump(tester, fixture);

      await controller.pickSecond('recoveryTime');
      await tester.pumpAndSettle();

      expect(controller.metricB.value, 'recoveryTime');
      expect(find.text('9'), findsOneWidget);
      expect(find.text('/30'), findsOneWidget);
      expect(find.text(CompareCopy.linkSome), findsOneWidget);
      expect(find.text(CompareCopy.legendName('recoveryTime')), findsOneWidget);
      expect(find.text('HRV ms'), findsOneWidget);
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
    expect(find.text('Energy'), findsNothing);
  });

  testWidgets('the close button shuts the sheet', (tester) async {
    await _pump(tester, CompareFixture.overlaid());

    await tester.tap(find.text('HRV'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(TdIcons.x));
    await tester.pumpAndSettle();

    expect(find.text(CompareCopy.pickHeading), findsNothing);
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

      await tester.tap(find.text('HRV'));
      await tester.pumpAndSettle();

      expect(find.text(CompareCopy.pickHeading), findsOneWidget);
      expect(find.text(CompareCopy.pickerCaption('HRV')), findsOneWidget);

      await tester.tap(find.text('Energy'));
      await tester.pumpAndSettle();

      expect(controller.metricB.value, 'energy');
      expect(find.text(CompareCopy.pickHeading), findsNothing);
      verify(
        () => fixture.metricSeries.fetchCompare(
          metricA: 'hrv',
          metricB: 'energy',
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

      await tester.tap(find.text('HRV'));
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

    final energy = Completer<EnergyDay>();
    when(() => fixture.energy.fetchDay(any())).thenAnswer((_) => energy.future);

    final load = controller.setRange(CompareRange.week);
    await tester.pump();

    expect(find.text(CompareCopy.pickHeading), findsOneWidget);
    expect(find.text('62'), findsNothing);

    energy.complete(const EnergyDay(dayKey: healthDayKey, now: 62));
    await load;
    await tester.pump();

    expect(find.text(CompareCopy.pickHeading), findsOneWidget);
    expect(find.text('62'), findsOneWidget);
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
