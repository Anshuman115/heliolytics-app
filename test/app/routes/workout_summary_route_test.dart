// ignore_for_file: deprecated_member_use


import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/recovery_time_summary_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/modules/workouts/views/workout_summary_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../core/support/component_harness.dart';
import '../../support/getx_test_helpers.dart';
import '../../support/setup_state_support.dart';
import '../modules/workouts/support/workout_summary_fixture.dart';

const String _id = 'act_01J';

void main() {
  setUpAll(loadOpenPencilFonts);

  setUp(() {
    Get.put(setupStateFor(), permanent: true);
  });

  tearDown(() {
    resetGetx();
  });

  test('the workout summary path encodes the id', () {
    expect(Routes.workoutSummary('act_01J'), '/workouts/summary/act_01J');
    expect(Routes.workoutSummary('a/b'), '/workouts/summary/a%2Fb');
    expect(() => Routes.workoutSummary(''), throwsArgumentError);
  });

  test('the local summary path carries the client id', () {
    expect(
      Routes.workoutSummaryLocal('w_1734'),
      '/workouts/summary/local/w_1734',
    );
    expect(() => Routes.workoutSummaryLocal(''), throwsArgumentError);
  });

  testWidgets('the route opens the workout named in the path', (tester) async {
    final harness = WorkoutSummaryHarness();
    Get.put<ActivitiesService>(harness.readActivities);
    Get.put<NotesService>(harness.readNotes);
    Get.put<MetricSeriesService>(harness.readSeries);
    Get.put<RecoveryTimeSummaryService>(harness.readRecovery);
    Get.put(harness.connectivity);

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          AppPages.pages.firstWhere(
            (page) => page.name == Routes.workoutSummaryPattern,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(Routes.workoutSummary(_id));
    await tester.pumpAndSettle();

    expect(find.byType(WorkoutSummaryView), findsOneWidget);
    expect(find.text('Outdoor Running'), findsOneWidget);
    verify(() => harness.readActivities.fetchDetail(_id)).called(1);
  });

  testWidgets('the local route opens the phone copy without reading the server', (
    tester,
  ) async {
    final harness = WorkoutSummaryHarness.local(
      notes: const {'workouts.summary.notSaved': 'negative split'},
    );
    final clientId = harness.localClientId!;
    Get.put<ActivitiesService>(harness.readActivities);
    Get.put<NotesService>(harness.readNotes);
    Get.put<MetricSeriesService>(harness.readSeries);
    Get.put<RecoveryTimeSummaryService>(harness.readRecovery);
    Get.put<WorkoutRecorderService>(harness.recorder!);
    Get.put(harness.connectivity);

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          AppPages.pages.firstWhere(
            (page) => page.name == Routes.workoutSummaryLocalPattern,
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(Routes.workoutSummaryLocal(clientId));
    await tester.pumpAndSettle();

    expect(find.byType(WorkoutSummaryView), findsOneWidget);
    expect(find.text('Not saved yet'), findsOneWidget);
    expect(find.text('Outdoor Running'), findsOneWidget);
    expect(find.text('6.0'), findsOneWidget);
    expect(find.text('negative split'), findsOneWidget);
    verifyNever(() => harness.readActivities.fetchDetail(any()));
  });
}
