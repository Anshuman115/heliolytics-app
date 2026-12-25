// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:share_plus/share_plus.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/steps.dart';
import 'package:heliolytics/data/models/week_summary.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/modules/today/bindings/your_week_binding.dart';
import 'package:heliolytics/modules/today/controllers/your_week_controller.dart';
import 'package:heliolytics/modules/today/views/your_week_copy.dart';
import 'package:heliolytics/modules/today/views/your_week_view.dart';

import '../../../core/support/component_harness.dart';
import '../today_test_support.dart';

WeekSummaryDay _day(int index, {bool recorded = true, int steps = 10860}) =>
    WeekSummaryDay(
      dayKey: shiftDayKey(todayKey, index),
      recorded: recorded,
      steps: recorded ? steps : null,
      goalMet: recorded,
      workouts: recorded ? 1 : 0,
      asleepAfter: recorded ? '22:45' : null,
    );

WeekSummary _week() => WeekSummary(
  weekStart: todayKey,
  days: [for (var i = 0; i < 7; i++) _day(i)],
  lastWeek: const WeekSummaryLastWeek(
    steps: 60000,
    workouts: 3,
  ),
  busiestDay: shiftDayKey(todayKey, 5),
);

void main() {
  setUpAll(loadOpenPencilFonts);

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

  YourWeekController build({
    Future<ShareResult> Function(ShareParams params)? share,
  }) => YourWeekController(
    week: week,
    metrics: metrics,
    steps: steps,
    activities: activities,
    notes: notes,
    connectivity: connectivity,
    now: fixedNow,
    share: share,
  );

  Future<YourWeekController> pumpPage(
    WidgetTester tester, {
    bool wait = true,
    bool settle = true,
    Future<ShareResult> Function(ShareParams params)? share,
  }) async {
    final controller = build(share: share);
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

  testWidgets('a note and sleep that answer after the week still show', (
    tester,
  ) async {
    final controller = await pumpPage(tester);

    controller.dayNotes.value = const DayNotes(
      dayKey: todayKey,
      notes: {YourWeekController.storyNoteSlot: 'a strong week'},
    );
    controller.asleepMinsByDay[todayKey] = 420;
    await tester.pump();

    expect(find.text('a strong week'), findsOneWidget);
    expect(find.text('7h 0m'), findsOneWidget);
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

  testWidgets('Share sends the displayed week and its numbers only', (
    tester,
  ) async {
    final sent = <ShareParams>[];
    await pumpPage(
      tester,
      share: (params) async {
        sent.add(params);
        return const ShareResult('', ShareResultStatus.success);
      },
    );

    await tester.tap(find.byIcon(TdIcons.share2));
    await tester.pumpAndSettle();

    final range = YourWeekCopy.weekRange(todayKey, shiftDayKey(todayKey, 6));
    expect(
      sent.single.text,
      '${YourWeekCopy.title} · $range\n'
      '10,860 steps a day\n'
      '7 workouts',
    );
    expect(find.text(YourWeekCopy.shareFailed), findsNothing);
  });

  testWidgets('a share sheet that cannot open says so', (tester) async {
    await pumpPage(tester, share: (_) async => throw StateError('no sheet'));

    await tester.tap(find.byIcon(TdIcons.share2));
    await tester.pumpAndSettle();

    expect(find.text(YourWeekCopy.shareFailed), findsOneWidget);
  });

  testWidgets('no Share is drawn while loading or after a failed read', (
    tester,
  ) async {
    when(
      () => week.fetchWeek(any()),
    ).thenAnswer((_) => Completer<WeekSummary>().future);
    final controller = await pumpPage(tester, wait: false, settle: false);
    unawaited(controller.load());
    await tester.pump();
    expect(find.byIcon(TdIcons.share2), findsNothing);

    when(() => week.fetchWeek(any())).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/api/week'),
    );
    await controller.load();
    await tester.pumpAndSettle();
    expect(controller.status.value, LoadStatus.failed);
    expect(find.byIcon(TdIcons.share2), findsNothing);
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
