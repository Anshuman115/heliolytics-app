// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/modules/today/bindings/today_binding.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/trends/bindings/trends_binding.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';
import '../../../support/fixed_today.dart';

const _day = '2026-12-01';

class _MockTrendsService extends Mock implements TrendsService {}

class _MockToday extends Mock implements TodayController {
  @override
  final onStart = InternalFinalCallback<void>(callback: () {});
  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockNotesService extends Mock implements NotesService {}

NotesService _notes() {
  final notes = _MockNotesService();
  when(
    () => notes.fetchDay(any()),
  ).thenAnswer((_) async => const DayNotes(dayKey: _day));
  return notes;
}

/// The shell route and a pushed page, so `open` has a stack to return to.
Widget _app() => GetMaterialApp(
  initialRoute: Routes.home,
  getPages: [
    GetPage<void>(name: Routes.home, page: () => const Text('shell')),
    GetPage<void>(name: '/detail', page: () => const Text('detail')),
  ],
);

TrendsController _putTrends(TrendsService service) {
  final controller = TrendsController(
    service,
    notes: _notes(),
    dayKeys: fixedToday(_day),
    initialMetric: 'hrv',
  );
  Get.put<TrendsController>(controller, tag: TrendsBinding.tag);
  return controller;
}

void main() {
  tearDown(Get.reset);

  test('go selects the tab in place', () {
    final nav = ShellNavController();
    expect(nav.tab.value, NavTab.today);

    nav.go(NavTab.trends);
    expect(nav.tab.value, NavTab.trends);

    nav.go(NavTab.you);
    expect(nav.tab.value, NavTab.you);
  });

  test('tells which tab is on show, the first one included', () {
    final shown = <NavTab>[];
    final nav = Get.put(ShellNavController(onTab: shown.add));

    nav.go(NavTab.ask);
    nav.go(NavTab.ask);

    expect(shown, [NavTab.today, NavTab.ask]);
  });

  testWidgets('returning to a tab reads again only what failed', (
    tester,
  ) async {
    var fail = true;
    final service = _MockTrendsService();
    when(() => service.hrvDay(any())).thenAnswer((_) async {
      if (fail) throw StateError('server away');
      return const MetricDaySummary(dayKey: _day, value: 52);
    });
    final trends = _putTrends(service);
    final nav = Get.put<ShellNavController>(ShellNavController());
    await tester.pumpWidget(_app());
    expect(trends.screenState, TrendsScreenState.failed);

    fail = false;
    await nav.open(NavTab.trends);
    await tester.pump();
    expect(trends.screenState, isNot(TrendsScreenState.failed));

    clearInteractions(service);
    await nav.open(NavTab.trends);
    await tester.pump();
    verifyNever(() => service.hrvDay(any()));
  });

  testWidgets('open from a pushed page returns to the shell and selects', (
    tester,
  ) async {
    final nav = Get.put<ShellNavController>(ShellNavController());
    await tester.pumpWidget(_app());

    Get.toNamed<void>('/detail');
    await tester.pumpAndSettle();
    expect(Get.currentRoute, '/detail');

    await nav.open(NavTab.you);
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.home);
    expect(nav.tab.value, NavTab.you);
  });

  testWidgets('open Today with a day shows that day', (tester) async {
    final nav = Get.put<ShellNavController>(ShellNavController());
    final today = _MockToday();
    when(today.retryFailed).thenAnswer((_) async {});
    when(() => today.selectDay(any())).thenAnswer((_) async {});
    Get.put<TodayController>(today, tag: TodayBinding.tag);
    await tester.pumpWidget(_app());

    await nav.open(NavTab.ask);
    await nav.open(NavTab.today);
    verifyNever(() => today.selectDay(any()));

    await nav.open(NavTab.today, dayKey: '2026-11-20');
    expect(nav.tab.value, NavTab.today);
    verify(() => today.selectDay('2026-11-20')).called(1);
  });

  testWidgets('open Trends hands the metric and day to the tab controller', (
    tester,
  ) async {
    final nav = Get.put<ShellNavController>(ShellNavController());
    final service = _MockTrendsService();
    when(
      () => service.hrvDay(any()),
    ).thenAnswer((_) async => const MetricDaySummary(dayKey: _day, value: 52));
    when(
      () => service.heartRateDay(any()),
    ).thenAnswer((_) async => const MetricDaySummary(dayKey: _day, value: 68));
    final trends = _putTrends(service);
    await tester.pumpWidget(_app());

    await nav.open(
      NavTab.trends,
      metric: 'continuous_hr',
      dayKey: '2026-11-20',
    );
    await tester.pump();

    expect(nav.tab.value, NavTab.trends);
    expect(trends.metric.value, TrendsMetric.heartRate);
    expect(trends.dayKey.value, '2026-11-20');
    verify(() => service.heartRateDay('2026-11-20')).called(1);
  });

  testWidgets('an unknown metric id opens the unknown-metric frame', (
    tester,
  ) async {
    final nav = Get.put<ShellNavController>(ShellNavController());
    final service = _MockTrendsService();
    when(
      () => service.hrvDay(any()),
    ).thenAnswer((_) async => const MetricDaySummary(dayKey: _day, value: 52));
    final trends = _putTrends(service);
    await tester.pumpWidget(_app());

    await nav.open(NavTab.trends, metric: 'skin_temp_v2');

    expect(trends.unknownMetric.value, isTrue);
    expect(trends.unknownLinkName.value, 'skin_temp_v2');
    expect(trends.screenState, TrendsScreenState.unknownMetric);
  });

  testWidgets('a trends link with no metric keeps the selection', (
    tester,
  ) async {
    final nav = Get.put<ShellNavController>(ShellNavController());
    final service = _MockTrendsService();
    when(
      () => service.hrvDay(any()),
    ).thenAnswer((_) async => const MetricDaySummary(dayKey: _day, value: 52));
    final trends = _putTrends(service);
    await tester.pumpWidget(_app());
    clearInteractions(service);

    await nav.open(NavTab.trends);

    expect(nav.tab.value, NavTab.trends);
    expect(trends.metric.value, TrendsMetric.hrv);
    verifyNever(() => service.hrvDay(any()));
  });
}
