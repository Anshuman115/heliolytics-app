// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/data/models/edit_workout_request.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/edit_workout/controllers/edit_workout_controller.dart';
import 'package:heliolytics/app/modules/edit_workout/views/edit_workout_view.dart';
import 'package:heliolytics/app/modules/workouts/controllers/workout_summary_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/workout_summary_copy.dart';
import 'package:heliolytics/app/modules/workouts/views/workout_summary_view.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../../edit_workout/edit_workout_test_support.dart';
import '../support/workout_summary_fixture.dart';

/// Puts the delete route's controller with the summary harness's recorder, so
/// the local discard path deletes the same copy the summary reads.
class _EditDeleteBinding extends Bindings {
  _EditDeleteBinding(this.harness, this.fixture);

  final WorkoutSummaryHarness harness;
  final EditWorkoutFixture fixture;

  @override
  void dependencies() {
    Get.put(
      EditWorkoutController(
        request: Get.arguments as EditWorkoutRequest,
        activities: fixture.activities,
        series: fixture.series,
        hrZones: fixture.hrZones,
        recorder: harness.recorder,
        now: () => editWorkoutNow,
      ),
    );
  }
}

Future<WorkoutSummaryController> _pumpSummary(
  WidgetTester tester, {
  required WorkoutSummaryHarness harness,
  String? localRoute,
}) async {
  final summary = harness.controller();
  Get.put(summary);
  final edit = EditWorkoutFixture()..setUp();
  final route = localRoute ?? Routes.workoutSummary(workoutSummaryId);
  await tester.pumpWidget(
    GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: tdTheme(TdMode.light, TdDayState.on),
      initialRoute: '/home',
      getPages: [
        GetPage(
          name: '/home',
          page: () => const Scaffold(body: Text('Home')),
        ),
        GetPage(
          name: route,
          page: () => const WorkoutSummaryView(),
        ),
        GetPage(
          name: Routes.editWorkout,
          page: () => const EditWorkoutView(),
          binding: _EditDeleteBinding(harness, edit),
        ),
        GetPage(
          name: '/other',
          page: () => const Scaffold(body: Text('Other')),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
  unawaited(Get.toNamed<void>(route));
  await tester.pumpAndSettle();
  return summary;
}

Future<void> _delete(WidgetTester tester) async {
  await tester.tap(find.text('Delete workout'));
  await tester.pumpAndSettle();
  expect(find.text('Delete this workout?'), findsOneWidget);
  await tester.tap(find.text('Delete'));
  await tester.pumpAndSettle();
  expect(find.text('Workout deleted'), findsOneWidget);
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('delete offers one Undo and the timeout leaves only its page', (
    tester,
  ) async {
    final harness = WorkoutSummaryHarness();
    await _pumpSummary(tester, harness: harness);

    await _delete(tester);
    expect(find.text('Undo'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Workout done'), findsNothing);
    expect(find.text('Workout deleted'), findsNothing);
  });

  testWidgets('a timeout over another route never pops that route', (
    tester,
  ) async {
    final harness = WorkoutSummaryHarness();
    await _pumpSummary(tester, harness: harness);
    await _delete(tester);

    unawaited(Get.toNamed<void>('/other'));
    await tester.pumpAndSettle();
    expect(find.text('Other'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.text('Other'), findsOneWidget);
    Get.back<void>();
    await tester.pumpAndSettle();
    expect(find.text('Workout done'), findsOneWidget);
    expect(find.text('Workout deleted'), findsNothing);
  });

  testWidgets('Undo cancels the timeout and reloads once', (tester) async {
    final harness = WorkoutSummaryHarness();
    await _pumpSummary(tester, harness: harness);
    await _delete(tester);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(find.text('Workout deleted'), findsNothing);
    expect(find.text('Workout done'), findsOneWidget);
    verify(() => harness.readActivities.restoreActivity(workoutSummaryId))
        .called(1);
    verify(
      () => harness.readActivities.fetchDetail(workoutSummaryId),
    ).called(2);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Workout done'), findsOneWidget);
  });

  testWidgets('a failed restore says so and never claims success', (
    tester,
  ) async {
    final harness = WorkoutSummaryHarness();
    when(() => harness.readActivities.restoreActivity(any())).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/activities/act_01J',
      ),
    );
    await _pumpSummary(tester, harness: harness);
    await _delete(tester);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(find.text(WorkoutSummaryCopy.restoreFailed), findsOneWidget);
    expect(find.text('Workout deleted'), findsNothing);
    expect(find.text('Close'), findsOneWidget);
    expect(find.text('Home'), findsNothing);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text(WorkoutSummaryCopy.restoreFailed), findsNothing);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Workout done'), findsNothing);
  });

  testWidgets('a failed restore Close over another route leaves it alone', (
    tester,
  ) async {
    final harness = WorkoutSummaryHarness();
    when(() => harness.readActivities.restoreActivity(any())).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/activities/act_01J',
      ),
    );
    final summary = await _pumpSummary(tester, harness: harness);
    await _delete(tester);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text(WorkoutSummaryCopy.restoreFailed), findsOneWidget);

    unawaited(Get.toNamed<void>('/other'));
    await tester.pumpAndSettle();
    expect(find.text('Other'), findsOneWidget);

    summary.closeRestoreFailure();
    await tester.pumpAndSettle();

    expect(find.text('Other'), findsOneWidget);
    expect(find.text(WorkoutSummaryCopy.restoreFailed), findsNothing);
    Get.back<void>();
    await tester.pumpAndSettle();
    expect(find.text('Workout done'), findsOneWidget);
  });

  testWidgets('a double tap opens one confirm and the button re-enables', (
    tester,
  ) async {
    final harness = WorkoutSummaryHarness();
    await _pumpSummary(tester, harness: harness);

    final button = tester.widget<TdButton>(
      find.widgetWithText(TdButton, 'Delete workout'),
    );
    button.onPressed!();
    button.onPressed!();
    await tester.pumpAndSettle();

    expect(find.text('Delete this workout?'), findsOneWidget);
    expect(find.byType(EditWorkoutView), findsOneWidget);
    expect(
      tester
          .widget<TdButton>(
            find.widgetWithText(
              TdButton,
              'Delete workout',
              skipOffstage: false,
            ),
          )
          .onPressed,
      isNull,
    );

    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this workout?'), findsNothing);

    final again = tester.widget<TdButton>(
      find.widgetWithText(TdButton, 'Delete workout'),
    );
    expect(again.onPressed, isNotNull);
    again.onPressed!();
    await tester.pumpAndSettle();
    expect(find.text('Delete this workout?'), findsOneWidget);
  });
}
