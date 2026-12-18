// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/edit_workout_request.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/modules/activity/views/activity_view.dart';
import 'package:heliolytics/app/modules/all_workouts/controllers/all_workouts_controller.dart';
import 'package:heliolytics/app/modules/all_workouts/views/all_workouts_view.dart';
import 'package:heliolytics/app/modules/workouts/views/workout_summary_view.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../activity/views/activity_view_test_support.dart';
import '../all_workouts/support/all_workouts_fixture.dart';
import '../workouts/support/workout_summary_fixture.dart';
import '../workouts/views/workout_summary_scenes.dart';

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('All workouts Add one opens Edit workout add for today', (
    tester,
  ) async {
    final activities = MockAllWorkoutsActivities();
    when(
      () => activities.fetchRange(any(), any(), sport: any(named: 'sport')),
    ).thenAnswer((_) async => const []);
    final controller = AllWorkoutsController(
      activities: activities,
      connectivity: ConnectivityState(),
      now: allWorkoutsNow,
    );
    Get.put(controller);
    EditWorkoutRequest? captured;

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        debugShowCheckedModeBanner: false,
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const AllWorkoutsView()),
          GetPage<void>(
            name: Routes.editWorkout,
            page: () {
              captured = Get.arguments as EditWorkoutRequest?;
              return const Text('edit stub');
            },
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Add one'), findsOneWidget);

    await tester.tap(find.text('Add one'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.editWorkout);
    expect(captured, isNotNull);
    expect(captured!.mode, EditWorkoutMode.add);
    expect(captured!.dayKey, allWorkoutsToday);
    expect(captured!.sportId, 'free_training');
  });

  testWidgets("All workouts plus opens Edit workout add on the newest sport", (
    tester,
  ) async {
    final activities = MockAllWorkoutsActivities();
    when(
      () => activities.fetchRange(any(), any(), sport: any(named: 'sport')),
    ).thenAnswer(
      (_) async => [
        allWorkoutsRow(
          id: 'act_run',
          dayKey: allWorkoutsToday,
          startedAt: DateTime.utc(2026, 11, 30, 1, 40),
          trainingLoad: 9.6,
          loadVsUsual: 1.08,
        ),
      ],
    );
    final controller = AllWorkoutsController(
      activities: activities,
      connectivity: ConnectivityState(),
      now: allWorkoutsNow,
    );
    Get.put(controller);
    EditWorkoutRequest? captured;

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        debugShowCheckedModeBanner: false,
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const AllWorkoutsView()),
          GetPage<void>(
            name: Routes.editWorkout,
            page: () {
              captured = Get.arguments as EditWorkoutRequest?;
              return const Text('edit stub');
            },
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(TdIcons.plus));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.editWorkout);
    expect(captured!.mode, EditWorkoutMode.add);
    expect(captured!.dayKey, allWorkoutsToday);
    expect(captured!.sportId, 'run');
  });

  testWidgets('Activity pencil opens Edit workout trim for the recorded run', (
    tester,
  ) async {
    final fixture = ActivityViewFixture()..daily();
    fixture.put();
    EditWorkoutRequest? captured;

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        debugShowCheckedModeBanner: false,
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(
            name: '/start',
            page: () => themed(
              TdMode.light,
              TdDayState.on,
              const ActivityView(),
            ),
          ),
          GetPage<void>(
            name: Routes.editWorkout,
            page: () {
              captured = Get.arguments as EditWorkoutRequest?;
              return const Text('edit stub');
            },
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(TdIcons.pencil), findsOneWidget);

    await tester.tap(find.byIcon(TdIcons.pencil));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.editWorkout);
    expect(captured, isNotNull);
    expect(captured!.mode, EditWorkoutMode.trim);
    expect(captured!.activityId, 'act_01J');
    expect(captured!.dayKey, activityDay);
    expect(captured!.start, activityStart);
    expect(captured!.end, activityEnd);
    expect(captured!.maxHr, 176);
    expect(captured!.samples, isNotEmpty);
  });

  testWidgets('Workout summary pencil opens Edit workout trim for the workout', (
    tester,
  ) async {
    final scene = WorkoutSummaryScene.strength();
    scene.put();
    EditWorkoutRequest? captured;

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        debugShowCheckedModeBanner: false,
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(
            name: '/start',
            page: () => themeWithoutMaterial(
              TdMode.light,
              TdDayState.on,
              const WorkoutSummaryView(),
            ),
          ),
          GetPage<void>(
            name: Routes.editWorkout,
            page: () {
              captured = Get.arguments as EditWorkoutRequest?;
              return const Text('edit stub');
            },
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(TdIcons.pencil), findsOneWidget);

    await tester.tap(find.byIcon(TdIcons.pencil));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.editWorkout);
    expect(captured!.mode, EditWorkoutMode.trim);
    expect(captured!.activityId, workoutSummaryId);
    expect(captured!.dayKey, workoutSummaryDayKey);
    expect(captured!.start, scene.harness.detail.startedAt);
    expect(captured!.end, scene.harness.detail.endedAt);
    expect(captured!.maxHr, scene.harness.detail.maxHr);
  });

  testWidgets('Workout summary Delete workout opens the delete confirm', (
    tester,
  ) async {
    final scene = WorkoutSummaryScene.run();
    scene.put();
    EditWorkoutRequest? captured;

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        debugShowCheckedModeBanner: false,
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(
            name: '/start',
            page: () => themeWithoutMaterial(
              TdMode.light,
              TdDayState.on,
              const WorkoutSummaryView(),
            ),
          ),
          GetPage<void>(
            name: Routes.editWorkout,
            page: () {
              captured = Get.arguments as EditWorkoutRequest?;
              return const Text('edit stub');
            },
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Delete workout'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.editWorkout);
    expect(captured!.mode, EditWorkoutMode.delete);
    expect(captured!.activityId, workoutSummaryId);
    expect(captured!.dayKey, workoutSummaryDayKey);
  });
}
