// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/edit_workout_request.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/modules/edit_workout/bindings/edit_workout_binding.dart';
import 'package:heliolytics/app/modules/edit_workout/controllers/edit_workout_controller.dart';
import 'package:heliolytics/app/modules/edit_workout/views/edit_workout_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../../support/hr_zones_support.dart';
import '../../support/setup_state_support.dart';
import '../modules/edit_workout/edit_workout_test_support.dart';

void main() {
  setUpAll(registerEditWorkoutFallbacks);

  setUp(() {
    Get.put(setupStateFor(), permanent: true);
    Get.put<HrZonesService>(resolvedHrZones());
    Get.put<WorkoutRecorderService>(MockEditWorkoutRecorder());
  });

  tearDown(resetGetx);

  test('the edit workout route is a non-opaque sheet over the page', () {
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.editWorkout,
    );

    expect(page.opaque, isFalse);
    expect(page.fullscreenDialog, isTrue);
    expect(page.transition, Transition.noTransition);
    expect(page.binding, isA<EditWorkoutBinding>());
    expect(page.middlewares, isNotEmpty);
  });

  testWidgets('the route opens Edit workout on the trim request argument', (
    tester,
  ) async {
    final activities = MockEditWorkoutActivities();
    final series = MockEditWorkoutSeries();
    when(
      () => series.fetchHeartRateForDay(any()),
    ).thenAnswer((_) async => trimSamples());
    Get.put<ActivitiesService>(activities);
    Get.put<MetricSeriesService>(series);

    await tester.pumpWidget(
      GetMaterialApp(
        debugShowCheckedModeBanner: false,
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('home')),
          AppPages.pages.firstWhere((page) => page.name == Routes.editWorkout),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(Routes.editWorkout, arguments: trimRequest());
    await tester.pumpAndSettle();

    expect(find.byType(EditWorkoutView), findsOneWidget);
    expect(find.text('TRIM START AND END'), findsOneWidget);
    expect(find.text('Trim workout'), findsOneWidget);
    final controller = Get.find<EditWorkoutController>();
    expect(controller.mode, EditWorkoutMode.trim);
    expect(controller.activityId, editWorkoutId);
    expect(controller.dayKey.value, editWorkoutDayKey);
    expect(controller.start.value, trimDraftStart);
    expect(controller.end.value, trimDraftEnd);
  });

  testWidgets('the route without an argument falls back to add today', (
    tester,
  ) async {
    final activities = MockEditWorkoutActivities();
    final series = MockEditWorkoutSeries();
    when(
      () => series.fetchHeartRateForDay(any()),
    ).thenAnswer((_) async => const []);
    Get.put<ActivitiesService>(activities);
    Get.put<MetricSeriesService>(series);

    await tester.pumpWidget(
      GetMaterialApp(
        debugShowCheckedModeBanner: false,
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('home')),
          AppPages.pages.firstWhere((page) => page.name == Routes.editWorkout),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(Routes.editWorkout);
    await tester.pumpAndSettle();

    expect(find.byType(EditWorkoutView), findsOneWidget);
    expect(find.text('ADD A WORKOUT'), findsOneWidget);
    expect(find.text('When was it?'), findsOneWidget);
    final controller = Get.find<EditWorkoutController>();
    expect(controller.mode, EditWorkoutMode.add);
    expect(controller.sportId.value, 'free_training');
  });
}
