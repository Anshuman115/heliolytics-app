// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/edit_workout_request.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/modules/edit_workout/controllers/edit_workout_controller.dart';
import 'package:heliolytics/modules/edit_workout/views/edit_workout_view.dart';
import 'package:heliolytics/modules/workouts/controllers/workout_summary_controller.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_copy.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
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
  await pickFromMoreMenu(tester, 'Delete workout');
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
    expect(find.text('Workout'), findsNothing);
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
    expect(find.text('Workout'), findsOneWidget);
    expect(find.text('Workout deleted'), findsNothing);
  });

  testWidgets('Undo cancels the timeout and reloads once', (tester) async {
    final harness = WorkoutSummaryHarness();
    await _pumpSummary(tester, harness: harness);
    await _delete(tester);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(find.text('Workout deleted'), findsNothing);
    expect(find.text('Workout'), findsOneWidget);
    verify(() => harness.readActivities.restoreActivity(workoutSummaryId))
        .called(1);
    verify(
      () => harness.readActivities.fetchDetail(workoutSummaryId),
    ).called(2);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Workout'), findsOneWidget);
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
    expect(find.text('Workout'), findsNothing);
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
    expect(find.text('Workout'), findsOneWidget);
  });

  testWidgets('a double tap opens one confirm and the button re-enables', (
    tester,
  ) async {
    final harness = WorkoutSummaryHarness();
    await _pumpSummary(tester, harness: harness);

    TdIconButton more() => tester.widget<TdIconButton>(
      find.ancestor(
        of: find.byIcon(TdIcons.ellipsis, skipOffstage: false),
        matching: find.byType(TdIconButton, skipOffstage: false),
      ),
    );
    await openMoreMenu(tester, 'Delete workout');
    final item = find.text('Delete workout');
    await tester.tap(item);
    await tester.tap(item, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('Delete this workout?'), findsOneWidget);
    expect(find.byType(EditWorkoutView), findsOneWidget);
    expect(more().onPressed, isNull);

    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this workout?'), findsNothing);
    verifyNever(() => harness.readActivities.deleteActivity(any()));

    expect(more().onPressed, isNotNull);
    await pickFromMoreMenu(tester, 'Delete workout');
    expect(find.text('Delete this workout?'), findsOneWidget);
  });

  testWidgets('Back and a tap outside close only the menu', (tester) async {
    final harness = WorkoutSummaryHarness();
    await _pumpSummary(tester, harness: harness);

    await openMoreMenu(tester, 'Delete workout');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Delete workout'), findsNothing);
    expect(find.text('Workout'), findsOneWidget);

    await openMoreMenu(tester, 'Delete workout');
    await tester.tapAt(const Offset(20, 500));
    await tester.pumpAndSettle();
    expect(find.text('Delete workout'), findsNothing);
    expect(find.text('Workout'), findsOneWidget);
    expect(find.byType(EditWorkoutView), findsNothing);
  });

  testWidgets('a pick after the workout can no longer be deleted does nothing', (
    tester,
  ) async {
    final harness = WorkoutSummaryHarness();
    final summary = await _pumpSummary(tester, harness: harness);
    await openMoreMenu(tester, 'Delete workout');

    summary.deletedToast.value = true;
    await tester.pump();
    expect(summary.canDelete, isFalse);
    await tester.tap(find.text('Delete workout'));
    await tester.pumpAndSettle();

    expect(find.byType(EditWorkoutView), findsNothing);
    expect(find.text('Workout'), findsOneWidget);
  });

  testWidgets('a phone copy that uploads under the menu is not discarded', (
    tester,
  ) async {
    final harness = WorkoutSummaryHarness.local();
    await _pumpSummary(
      tester,
      harness: harness,
      localRoute: Routes.workoutSummaryLocal(harness.localClientId!),
    );
    await openMoreMenu(tester, 'Discard phone copy');

    await harness.recorder!.retryUpload();
    await tester.pumpAndSettle();
    expect(find.text('Outdoor Running'), findsOneWidget);
    await tester.tap(find.text('Discard phone copy'));
    await tester.pumpAndSettle();

    expect(find.byType(EditWorkoutView), findsNothing);
    verifyNever(() => harness.readActivities.deleteActivity(any()));
  });

  testWidgets('no menu while the upload runs its course', (tester) async {
    final harness = WorkoutSummaryHarness.local(notSaved: false);
    final summary = await _pumpSummary(
      tester,
      harness: harness,
      localRoute: Routes.workoutSummaryLocal(harness.localClientId!),
    );
    expect(summary.state, WorkoutSummaryState.saving);

    await tester.tap(find.byIcon(TdIcons.ellipsis), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.byType(PopupMenuItem<bool>), findsNothing);
    expect(find.text('Done'), findsOneWidget);
  });
}
