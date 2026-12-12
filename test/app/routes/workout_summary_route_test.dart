// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/recovery_time_summary_service.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/modules/workouts/bindings/workout_summary_binding.dart';
import 'package:heliolytics/app/modules/workouts/views/workout_summary_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/workouts/support/workout_summary_fixture.dart';

const String _id = 'act_01J';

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

class _Onboarded extends OnboardingNotifier {
  @override
  OnboardingState build() =>
      const OnboardingState(onboardingComplete: true, profile: null);
}

void main() {
  setUpAll(_loadAppFonts);
  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [onboardingProvider.overrideWith(_Onboarded.new)],
    );
    Get.put(SetupStateService(container), permanent: true);
  });

  tearDown(() {
    resetGetx();
    container.dispose();
  });

  test('the workout summary route carries the id in the path', () {
    expect(Routes.workoutSummaryPattern, '/workouts/summary/:id');
    expect(Routes.workoutSummary('act_01J'), '/workouts/summary/act_01J');
    expect(Routes.workoutSummary('a/b'), '/workouts/summary/a%2Fb');
    expect(() => Routes.workoutSummary(''), throwsArgumentError);

    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.workoutSummaryPattern,
    );
    expect(page.binding, isA<WorkoutSummaryBinding>());
    expect(page.page(), isA<WorkoutSummaryView>());
    expect(page.opaque, isTrue);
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
}
