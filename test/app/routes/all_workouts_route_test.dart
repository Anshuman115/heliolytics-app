// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/modules/all_workouts/views/all_workouts_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../../support/setup_state_support.dart';
import '../modules/all_workouts/support/all_workouts_fixture.dart';
import '../modules/workouts/live_distance_test_support.dart';

void main() {
  setUpAll(() {
    registerFallbackValue('');
    registerFallbackValue(liveFallbackSession());
  });

  setUp(() {
    Get.put(setupStateFor(), permanent: true);
  });

  tearDown(resetGetx);

  testWidgets('the all workouts route opens the view and lists activities', (
    tester,
  ) async {
    final activities = MockAllWorkoutsActivities();
    final today = todayDayKey();
    final row = allWorkoutsRow(
      dayKey: today,
      startedAt: DateTime.now().toUtc(),
      trainingLoad: 9.6,
      loadVsUsual: 1.1,
    );
    when(
      () => activities.fetchRange(
        any(),
        any(),
        sport: any(named: 'sport'),
        sportType: any(named: 'sportType'),
      ),
    ).thenAnswer((_) async => [row]);
    Get.put<ActivitiesService>(activities);
    Get.put(ConnectivityState());

    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          AppPages.pages.firstWhere((page) => page.name == Routes.allWorkouts),
          GetPage<void>(
            name: Routes.workoutSummaryPattern,
            page: () => Text('summary ${Get.parameters[Routes.idParam]}'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(Routes.allWorkouts);
    await tester.pumpAndSettle();

    expect(find.byType(AllWorkoutsView), findsOneWidget);
    expect(find.text('Outdoor Running'), findsOneWidget);
    expect(find.text('Load 9.6'), findsOneWidget);
    verify(
      () => activities.fetchRange(
        any(),
        any(),
        sport: any(named: 'sport'),
        sportType: any(named: 'sportType'),
      ),
    ).called(1);
  });

  testWidgets('ending a saved workout opens its summary route', (tester) async {
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          GetPage<void>(
            name: Routes.workoutSummaryPattern,
            page: () => Text('summary ${Get.parameters[Routes.idParam]}'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    final harness = LiveDistanceFixture.create();
    await harness.controller.load();
    when(() => harness.uploader.upsert(any(), any())).thenAnswer((
      invocation,
    ) async {
      final session = invocation.positionalArguments[1] as WorkoutSession;
      return session.copyWith(id: 'act_saved');
    });

    await harness.controller.stop();
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.workoutSummary('act_saved'));
    expect(find.text('summary act_saved'), findsOneWidget);
  });
}
