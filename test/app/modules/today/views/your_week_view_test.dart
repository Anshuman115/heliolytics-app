// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/steps.dart';
import 'package:heliolytics/app/data/models/week_summary.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/modules/today/bindings/your_week_binding.dart';
import 'package:heliolytics/app/modules/today/controllers/your_week_controller.dart';
import 'package:heliolytics/app/modules/today/views/your_week_copy.dart';
import 'package:heliolytics/app/modules/today/views/your_week_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../today_test_support.dart';

WeekSummaryDay _day(int index, {bool recorded = true, int steps = 10860}) =>
    WeekSummaryDay(
      dayKey: shiftDayKey(todayKey, index),
      recorded: recorded,
      steps: recorded ? steps : null,
      goalMet: recorded,
      activeMin: recorded ? 42 : null,
      workouts: recorded ? 1 : 0,
      asleepAfter: recorded ? '22:45' : null,
    );

WeekSummary _week() => WeekSummary(
  weekStart: todayKey,
  days: [for (var i = 0; i < 7; i++) _day(i)],
  lastWeek: const WeekSummaryLastWeek(
    steps: 60000,
    activeMin: 380,
    workouts: 3,
  ),
  busiestDay: shiftDayKey(todayKey, 5),
);

Future<void> _loadAppFonts() async {
  final manifest =
      json.decode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    if (!const {'Space Grotesk', 'Caveat', 'Space Mono'}.contains(family)) {
      continue;
    }
    final loader = FontLoader(family);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

void main() {
  setUpAll(_loadAppFonts);

  late MockWeek week;
  late MockMetrics metrics;
  late MockDailySteps steps;
  late MockActivities activities;
  late MockNotes notes;
  late ConnectivityState connectivity;

  setUp(() {
    week = MockWeek();
    metrics = MockMetrics();
    steps = MockDailySteps();
    activities = MockActivities();
    notes = MockNotes();
    connectivity = ConnectivityState();
    when(() => week.fetchWeek(any())).thenAnswer((_) async => _week());
    when(
      () => metrics.fetchRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async => const <DayMetric>[]);
    when(
      () => steps.fetchDay(any()),
    ).thenAnswer((_) async => const StepsDay(dayKey: todayKey, goal: 10000));
    when(
      () => activities.fetchRange(any(), any()),
    ).thenAnswer((_) async => const <ActivityMetric>[]);
    when(
      () => notes.fetchDay(any()),
    ).thenAnswer((_) async => const DayNotes(dayKey: todayKey, notes: {}));
  });

  YourWeekController build() => YourWeekController(
    week: week,
    metrics: metrics,
    steps: steps,
    activities: activities,
    notes: notes,
    connectivity: connectivity,
    now: fixedNow,
  );

  Future<YourWeekController> pumpPage(
    WidgetTester tester, {
    bool wait = true,
    bool settle = true,
  }) async {
    final controller = build();
    Get.put<YourWeekController>(controller, tag: YourWeekBinding.tag);
    addTearDown(() {
      if (Get.isRegistered<YourWeekController>(tag: YourWeekBinding.tag)) {
        Get.delete<YourWeekController>(tag: YourWeekBinding.tag, force: true);
      }
    });
    if (wait) await controller.load();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox.fromSize(
          size: const Size(360, 760),
          child: themed(TdMode.light, TdDayState.on, const YourWeekView()),
        ),
      ),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
    return controller;
  }

  testWidgets('the loaded week draws the story', (tester) async {
    await pumpPage(tester);
    expect(find.text(YourWeekCopy.title), findsOneWidget);
    expect(find.text(YourWeekCopy.weekInNumbers), findsOneWidget);
    expect(find.text(YourWeekCopy.dayByDay), findsOneWidget);
  });

  testWidgets('the day by day link swaps the page', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.text(YourWeekCopy.dayByDay));
    await tester.pumpAndSettle();
    expect(find.text(YourWeekCopy.asleepCounts), findsOneWidget);
    expect(find.text(YourWeekCopy.dayTitle('2026-11-30')), findsOneWidget);
  });

  testWidgets('a week in flight draws the skeleton', (tester) async {
    when(
      () => week.fetchWeek(any()),
    ).thenAnswer((_) => Completer<WeekSummary>().future);
    final controller = await pumpPage(tester, wait: false, settle: false);
    unawaited(controller.load());
    await tester.pump();
    expect(find.text(YourWeekCopy.weekInNumbers), findsOneWidget);
    expect(find.text(YourWeekCopy.dayByDay), findsNothing);
  });

  testWidgets('a failed read offers a retry', (tester) async {
    when(() => week.fetchWeek(any())).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/api/week'),
    );
    final controller = await pumpPage(tester);
    expect(controller.status.value, LoadStatus.failed);
    expect(find.text(YourWeekCopy.failedTitle), findsOneWidget);
    expect(find.text(YourWeekCopy.retry), findsOneWidget);
  });
}
