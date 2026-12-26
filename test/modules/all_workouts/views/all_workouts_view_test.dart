// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/modules/all_workouts/controllers/all_workouts_controller.dart';
import 'package:heliolytics/modules/all_workouts/views/all_workouts_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../support/all_workouts_fixture.dart';

Future<AllWorkoutsController> _pump(
  WidgetTester tester, {
  required MockAllWorkoutsActivities activities,
  List<ActivityMetric> rows = const [],
  bool fail = false,
  bool offline = false,
  TdMode mode = TdMode.light,
}) async {
  if (fail) {
    when(
      () => activities.fetchRange(
        any(),
        any(),
        sport: any(named: 'sport'),
        sportType: any(named: 'sportType'),
      ),
    ).thenThrow(StateError('api down'));
  } else {
    when(
      () => activities.fetchRange(
        any(),
        any(),
        sport: any(named: 'sport'),
        sportType: any(named: 'sportType'),
      ),
    ).thenAnswer((_) async => rows);
  }
  final connectivity = ConnectivityState()..offline.value = offline;
  final controller = AllWorkoutsController(
    activities: activities,
    connectivity: connectivity,
    now: allWorkoutsNow,
  );
  Get.put(controller);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: tdTheme(mode, TdDayState.on),
      initialRoute: '/start',
      getPages: [
        GetPage<void>(name: '/start', page: () => const AllWorkoutsView()),
        GetPage<void>(
          name: Routes.workoutSummaryPattern,
          page: () => Text('summary ${Get.parameters[Routes.idParam]}'),
        ),
        GetPage<void>(
          name: Routes.workoutSportChooser,
          page: () => const Text('chooser stub'),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

List<ActivityMetric> _weekRows() => [
  allWorkoutsRow(
    id: 'act_run',
    dayKey: '2026-11-30',
    startedAt: DateTime.utc(2026, 11, 30, 1, 40),
    durationSec: 2538,
    sportType: 1,
    sportName: 'Outdoor Running',
    trainingLoad: 9.6,
    loadVsUsual: 1.08,
  ),
  allWorkoutsRow(
    id: 'act_walk',
    dayKey: '2026-11-30',
    startedAt: DateTime.utc(2026, 11, 30, 12, 35),
    durationSec: 2112,
    sportType: 3,
    sportName: 'Walking',
    kind: ActivityKind.auto,
    auto: true,
    trainingLoad: 2.1,
    loadVsUsual: 0.24,
  ),
  allWorkoutsRow(
    id: 'act_strength',
    dayKey: '2026-11-29',
    startedAt: DateTime.utc(2026, 11, 29, 12),
    durationSec: 3124,
    sportType: 52,
    sportName: 'Strength',
    trainingLoad: 7.9,
    loadVsUsual: 0.89,
  ),
  allWorkoutsRow(
    id: 'act_yoga',
    dayKey: '2026-11-28',
    startedAt: DateTime.utc(2026, 11, 28, 16),
    durationSec: 2700,
    sportType: 60,
    sportName: 'Yoga',
  ),
];

void main() {
  setUpAll(() async {
    registerFallbackValue('');
    await loadOpenPencilFonts();
  });
  tearDown(resetGetx);

  testWidgets('list draws the hero, filters, day captions and rows', (
    tester,
  ) async {
    await _pump(
      tester,
      activities: MockAllWorkoutsActivities(),
      rows: _weekRows(),
    );

    expect(find.text('Workouts'), findsOneWidget);
    expect(find.text('RECORDED \u00b7 30 DAYS'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('workouts'), findsOneWidget);
    for (final chip in ['All', 'Run', 'Walk']) {
      expect(find.text(chip), findsOneWidget);
    }
    expect(find.text('Strength'), findsNWidgets(2));
    expect(find.text('Yoga'), findsNWidgets(2));
    expect(find.text('MON 30 NOV'), findsOneWidget);
    expect(find.text('Outdoor Running'), findsOneWidget);
    expect(find.text('7:10\u20137:52'), findsOneWidget);
    expect(find.text('42:18'), findsOneWidget);
    expect(find.text('Load 9.6'), findsOneWidget);
    expect(find.byIcon(TdIcons.arrowUp), findsOneWidget);
    expect(find.text('Walking'), findsOneWidget);
    expect(find.text('Auto'), findsOneWidget);
    expect(find.text('18:05\u201318:40'), findsOneWidget);
    expect(find.text('35:12'), findsOneWidget);
    expect(find.text('Load 2.1'), findsOneWidget);
    expect(find.text('SUN 29 NOV'), findsOneWidget);
    expect(find.text('SAT 28 NOV'), findsOneWidget);
    expect(find.text('Load \u2014'), findsOneWidget);
  });

  testWidgets('filter chips narrow the list and redraw the hero caption', (
    tester,
  ) async {
    final activities = MockAllWorkoutsActivities();
    await _pump(tester, activities: activities, rows: _weekRows());

    expect(find.text('RECORDED \u00b7 30 DAYS'), findsOneWidget);
    await tester.tap(find.text('Run'));
    await tester.pumpAndSettle();

    expect(find.text('RUNS \u00b7 30 DAYS'), findsOneWidget);
    expect(find.text('runs'), findsOneWidget);
  });

  testWidgets('list draws in dark', (tester) async {
    await _pump(
      tester,
      activities: MockAllWorkoutsActivities(),
      rows: _weekRows(),
      mode: TdMode.dark,
    );

    expect(find.text('Workouts'), findsOneWidget);
    expect(find.text('Outdoor Running'), findsOneWidget);
    expect(find.text('Load 9.6'), findsOneWidget);
  });

  testWidgets('tapping a row opens the summary for its id', (tester) async {
    await _pump(
      tester,
      activities: MockAllWorkoutsActivities(),
      rows: _weekRows(),
    );

    await tester.tap(find.text('Outdoor Running'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.workoutSummary('act_run'));
    expect(find.text('summary act_run'), findsOneWidget);
  });

  testWidgets('the loading state draws skeletons until the read lands', (
    tester,
  ) async {
    final activities = MockAllWorkoutsActivities();
    final gate = Completer<List<ActivityMetric>>();
    when(
      () => activities.fetchRange(
        any(),
        any(),
        sport: any(named: 'sport'),
        sportType: any(named: 'sportType'),
      ),
    ).thenAnswer((_) => gate.future);

    final controller = AllWorkoutsController(
      activities: activities,
      connectivity: ConnectivityState(),
      now: allWorkoutsNow,
    );
    Get.put(controller);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const AllWorkoutsView()),
        ],
      ),
    );
    await tester.pump();

    expect(controller.state, AllWorkoutsState.loading);
    expect(find.text('RECORDED \u00b7 30 DAYS'), findsNothing);
    expect(find.byType(TdSkeleton), findsWidgets);

    gate.complete(_weekRows());
    await tester.pumpAndSettle();
    expect(find.text('RECORDED \u00b7 30 DAYS'), findsOneWidget);
  });

  testWidgets('the Badminton chip lists only badminton', (tester) async {
    final activities = MockAllWorkoutsActivities();
    await _pump(
      tester,
      activities: activities,
      rows: [
        allWorkoutsRow(id: 'game', sportType: 92, sportName: 'Badminton'),
        allWorkoutsRow(id: 'run'),
      ],
    );

    await tester.tap(find.widgetWithText(TdPill, 'Badminton'));
    await tester.pumpAndSettle();

    verify(
      () => activities.fetchRange(
        any(),
        any(),
        sport: 'badminton',
        sportType: 92,
      ),
    ).called(1);
    expect(find.text('BADMINTON \u00b7 30 DAYS'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('a sport with no rows says so, not that there are none at all', (
    tester,
  ) async {
    await _pump(tester, activities: MockAllWorkoutsActivities());

    await tester.ensureVisible(find.text('Yoga'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yoga'));
    await tester.pumpAndSettle();

    expect(find.text('No yoga in 30 days'), findsOneWidget);
  });

  testWidgets('empty draws the empty card and opens the sport chooser', (
    tester,
  ) async {
    await _pump(tester, activities: MockAllWorkoutsActivities());

    expect(find.text('0'), findsOneWidget);
    expect(find.text('No workouts yet'), findsOneWidget);
    expect(find.text("Yours and the strap's show here."), findsOneWidget);
    expect(find.text('Start workout'), findsOneWidget);
    expect(find.text('Add one'), findsOneWidget);
    expect(find.text('nothing yet'), findsOneWidget);

    await tester.tap(find.text('Start workout'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.workoutSportChooser);
    expect(find.text('chooser stub'), findsOneWidget);
  });

  testWidgets('error draws the error card and retries', (tester) async {
    final activities = MockAllWorkoutsActivities();
    await _pump(tester, activities: activities, fail: true);

    expect(find.text("Workouts didn't load"), findsOneWidget);
    expect(find.text("The API didn't answer. Try again."), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('nothing to show yet'), findsOneWidget);

    when(
      () => activities.fetchRange(
        any(),
        any(),
        sport: any(named: 'sport'),
        sportType: any(named: 'sportType'),
      ),
    ).thenAnswer((_) async => _weekRows());
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('Outdoor Running'), findsOneWidget);
  });

  testWidgets('offline draws the banner over the saved list', (tester) async {
    await _pump(
      tester,
      activities: MockAllWorkoutsActivities(),
      rows: _weekRows(),
      offline: true,
    );

    expect(find.text("You're offline"), findsOneWidget);
    expect(find.text('Saved copy shown'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Outdoor Running'), findsOneWidget);
  });
}
