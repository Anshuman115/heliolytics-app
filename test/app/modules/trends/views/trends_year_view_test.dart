// ignore_for_file: deprecated_member_use
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_top_bar.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/models/year_trend.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trend_metric_parts.dart';
import 'package:heliolytics/app/modules/trends/views/trends_view.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../../../support/fixed_today.dart';
import '../../../../support/getx_test_helpers.dart';
import '../../../core/support/component_harness.dart';
import 'trends_metric_fixtures.dart';
import 'trends_recovery_fixtures.dart';

void main() {
  tearDown(resetGetx);

  testWidgets('HRV Y shows its own year without the readiness counts', (
    tester,
  ) async {
    final service = MockTrendsService();
    when(() => service.hrvDay(any())).thenAnswer((_) async => hrvDayFixture());
    when(
      () => service.metricYear('hrv', now: any(named: 'now')),
    ).thenAnswer((_) async => recoveryYearFixture());
    final controller = _controller(service, 'hrv');

    await _pump(tester, controller);
    await tester.tap(find.text('Y'));
    await tester.pumpAndSettle();

    expect(controller.period.value, TrendPeriod.year);
    verify(() => service.metricYear('hrv', now: any(named: 'now'))).called(1);
    expect(find.text('HRV · AVERAGE · 12 MONTHS'), findsOneWidget);
    expect(find.text('ms'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.byType(BarChart), findsOneWidget);
    expect(find.text('Good weeks'), findsNothing);
  });

  testWidgets('Y is drawn off and does nothing on SpO2', (tester) async {
    final service = MockTrendsService();
    when(
      () => service.spo2Day(any()),
    ).thenAnswer((_) async => spo2DayFixture());
    final controller = _controller(service, 'spo2');

    await _pump(tester, controller);
    final dim = tester.element(find.text('Y')).td.dim;
    expect(tester.widget<Text>(find.text('Y')).style?.color, dim);
    await tester.tap(find.text('Y'));
    await tester.pumpAndSettle();

    expect(controller.period.value, TrendPeriod.day);
    verifyNever(() => service.metricYear(any(), now: any(named: 'now')));
  });

  group('the year arrows', () {
    late MockTrendsService service;

    setUp(() {
      service = MockTrendsService();
      when(
        () => service.recoveryDay(any()),
      ).thenAnswer((_) async => recoveryDayFixture());
      when(
        () => service.metricYear('readiness', now: any(named: 'now')),
      ).thenAnswer((_) async => _yearEnding(recoveryDayKey, today: 78));
      for (final to in ['2025-12-07', '2024-12-08']) {
        when(
          () => service.metricYear(
            'readiness',
            now: any(named: 'now'),
            to: to,
          ),
        ).thenAnswer((_) async => _yearEnding(to));
      }
    });

    Future<void> tapArrow(WidgetTester tester, Key key) async {
      await tester.ensureVisible(find.byKey(key));
      await tester.tap(find.byKey(key));
      await tester.pumpAndSettle();
    }

    testWidgets('previous shows the year before and next comes back to '
        'today without an end', (tester) async {
      final controller = _controller(service, 'recovery');
      await _pump(tester, controller);
      await tester.tap(find.text('Y'));
      await tester.pumpAndSettle();

      expect(find.text('DEC 8 – NOV 30'), findsOneWidget);
      expect(find.text('TODAY'), findsOneWidget);

      await tapArrow(tester, TrendPeriodNav.previousKey);

      expect(controller.yearTo.value, '2025-12-07');
      expect(find.text('DEC 9 – DEC 7'), findsOneWidget);
      expect(find.text('TODAY'), findsNothing);

      await tapArrow(tester, TrendPeriodNav.nextKey);

      expect(controller.yearTo.value, isNull);
      expect(find.text('DEC 8 – NOV 30'), findsOneWidget);
      expect(find.text('TODAY'), findsOneWidget);
      verify(
        () => service.metricYear('readiness', now: any(named: 'now')),
      ).called(2);
    });

    testWidgets('next is drawn off and does nothing on the latest year', (
      tester,
    ) async {
      final controller = _controller(service, 'recovery');
      await _pump(tester, controller);
      await tester.tap(find.text('Y'));
      await tester.pumpAndSettle();

      final next = find.descendant(
        of: find.byKey(TrendPeriodNav.nextKey),
        matching: find.byType(Icon),
      );
      expect(tester.widget<Icon>(next).color, tester.element(next).td.dim);
      await tapArrow(tester, TrendPeriodNav.nextKey);

      expect(controller.yearTo.value, isNull);
      verify(
        () => service.metricYear('readiness', now: any(named: 'now')),
      ).called(1);
    });
  });

  group('the top bar', () {
    testWidgets('has no tags entry, and the calendar opens Your week on the '
        'selected day', (tester) async {
      final service = MockTrendsService();
      when(
        () => service.recoveryDay(any()),
      ).thenAnswer((_) async => recoveryDayFixture());
      final controller = _controller(service, 'recovery');
      await _pump(tester, controller, routes: true);

      expect(find.byIcon(TdIcons.tags), findsNothing);
      await tester.tap(find.byIcon(TdIcons.calendarDays));
      await tester.pumpAndSettle();

      expect(
        find.text('week ${Get.parameters[Routes.dayKeyParam]}'),
        findsOneWidget,
      );
      expect(Get.parameters[Routes.dayKeyParam], recoveryDayKey);
    });

    testWidgets('draws the info icon only where an info sheet exists', (
      tester,
    ) async {
      final service = MockTrendsService();
      when(
        () => service.recoveryDay(any()),
      ).thenAnswer((_) async => recoveryDayFixture());
      when(
        () => service.hrvDay(any()),
      ).thenAnswer((_) async => hrvDayFixture());
      final info = find.descendant(
        of: find.byType(TdTopBar),
        matching: find.byIcon(TdIcons.info),
      );
      final controller = _controller(service, 'recovery');
      await _pump(tester, controller);

      expect(info, findsNothing);

      await controller.selectMetric(TrendsMetric.hrv);
      await tester.pumpAndSettle();
      expect(info, findsOneWidget);
      await tester.tap(info);
      await tester.pumpAndSettle();
      expect(controller.infoSheet.value, isTrue);
    });
  });

  testWidgets('Y is drawn live on HRV', (tester) async {
    final service = MockTrendsService();
    when(() => service.hrvDay(any())).thenAnswer((_) async => hrvDayFixture());
    final controller = _controller(service, 'hrv');

    await _pump(tester, controller);

    final td = tester.element(find.text('Y')).td;
    expect(tester.widget<Text>(find.text('Y')).style?.color, td.ink);
  });
}

TrendsController _controller(MockTrendsService service, String metric) {
  final controller = TrendsController(
    service,
    notes: notesService(),
    dayKeys: fixedToday(recoveryDayKey),
    initialMetric: metric,
  );
  Get.put(controller);
  return controller;
}

Future<void> _pump(
  WidgetTester tester,
  TrendsController controller, {
  bool routes = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 900);
  addTearDown(tester.view.reset);
  final home = themed(TdMode.light, TdDayState.on, const TrendsView());
  await tester.pumpWidget(
    routes
        ? GetMaterialApp(
            debugShowCheckedModeBanner: false,
            home: home,
            getPages: [
              GetPage<void>(
                name: Routes.yourWeek,
                page: () => Text('week ${Get.parameters[Routes.dayKeyParam]}'),
              ),
            ],
          )
        : MaterialApp(debugShowCheckedModeBanner: false, home: home),
  );
  await tester.pumpAndSettle();
}

/// A year of 52 weeks ending on [to], the last one partial: `from` is the
/// first week's Monday.
YearTrendSummary _yearEnding(String to, {int? today}) {
  final first = shiftDayKey(
    weekStartKey(to, startWeekday: DateTime.monday),
    -51 * 7,
  );
  return YearTrendSummary(
    today: today,
    trend: YearTrend(
      metricId: 'readiness',
      range: 'year',
      fromDayKey: first,
      toDayKey: to,
      counts: const YearTrendCounts(good: 28, fair: 19, low: 5),
      points: [
        for (var index = 0; index < 52; index++)
          YearTrendPoint(
            weekStart: shiftDayKey(first, index * 7),
            avg: 60 + (index % 5).toDouble(),
            daysWithData: 7,
          ),
      ],
    ),
  );
}
