// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_plans_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/modules/workouts/bindings/live_distance_binding.dart';
import 'package:heliolytics/app/modules/workouts/bindings/live_modes_binding.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_view.dart';
import 'package:heliolytics/app/modules/workouts/views/live_modes_view.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_view.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_chooser_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';

import '../modules/workouts/support/ready_fixture.dart';
import '../modules/workouts/support/sport_chooser_fixture.dart';
import '../../support/getx_test_helpers.dart';

class _Onboarded extends OnboardingNotifier {
  @override
  OnboardingState build() =>
      const OnboardingState(onboardingComplete: true, profile: null);
}

void main() {
  setUpAll(registerReadyFallbacks);

  late ProviderContainer container;
  late ReadyHarness harness;

  void start() {
    container = ProviderContainer(
      overrides: [
        authKeyStatusProvider.overrideWith((ref) async => true),
        onboardingProvider.overrideWith(_Onboarded.new),
      ],
    );
    Get.put(SetupStateService(container), permanent: true);
    harness = ReadyHarness();
    Get.put<ActivitiesService>(harness.readActivities);
    Get.put<WorkoutPlansService>(harness.readPlans);
    Get.put<WorkoutSetupStorage>(harness.storage);
    Get.put<NotesService>(harness.readNotes);
    Get.put<LiveHrService>(harness.liveHr);
    Get.put<BandSessionService>(harness.band);
    Get.put<ConnectivityState>(harness.connectivity);
    Get.put<ProfileService>(harness.readProfile);
  }

  tearDown(() {
    resetGetx();
    container.dispose();
  });

  GetPage<void> page(String name) =>
      AppPages.pages.firstWhere((page) => page.name == name);

  Widget app({
    required String initialRoute,
    List<GetPage<void>> pages = const [],
  }) => GetMaterialApp(
    theme: tdTheme(TdMode.light, TdDayState.on),
    initialRoute: initialRoute,
    getPages: [
      GetPage<void>(name: '/start', page: () => const Text('start')),
      ...pages,
    ],
  );

  testWidgets('the ready route opens the view for the sport in the path', (
    tester,
  ) async {
    start();
    await tester.pumpWidget(
      app(initialRoute: '/start', pages: [page(Routes.workoutReady)]),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(
      Routes.workoutReady,
      parameters: {Routes.sportParam: 'rowing_machine'},
    );
    await tester.pumpAndSettle();

    expect(find.byType(ReadyView), findsOneWidget);
    expect(Get.find<ReadyController>().sport.id, 'rowing_machine');
    expect(find.text('Rowing machine'), findsOneWidget);
    expect(find.text('Start rowing'), findsOneWidget);
  });

  testWidgets('the start button opens the live route for the sport', (
    tester,
  ) async {
    start();
    await tester.pumpWidget(
      app(
        initialRoute: '/start',
        pages: [
          page(Routes.workoutReady),
          GetPage<void>(
            name: Routes.workoutLive,
            page: () => const Text('live stub'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(
      Routes.workoutReady,
      parameters: {Routes.sportParam: 'run'},
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start run'));
    await tester.pumpAndSettle();

    expect(find.text('live stub'), findsOneWidget);
    expect(Get.parameters[Routes.sportParam], 'run');
    expect(harness.savedSetup, isNotNull);
  });

  test('the live route draws the live view over its own binding', () {
    final live = page(Routes.workoutLive);

    expect(live.binding, isA<LiveDistanceBinding>());
    expect(live.page(), isA<LiveDistanceView>());
  });

  test('the live modes route draws the modes view over its own binding', () {
    final live = page(Routes.workoutLiveModes);

    expect(live.binding, isA<LiveModesBinding>());
    expect(live.page(), isA<LiveModesView>());
  });

  testWidgets('a sport that is not a distance one opens the modes route', (
    tester,
  ) async {
    start();
    await tester.pumpWidget(
      app(
        initialRoute: '/start',
        pages: [
          page(Routes.workoutReady),
          GetPage<void>(
            name: Routes.workoutLiveModes,
            page: () => const Text('modes stub'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(
      Routes.workoutReady,
      parameters: {Routes.sportParam: 'rowing_machine'},
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start rowing'));
    await tester.pumpAndSettle();

    expect(find.text('modes stub'), findsOneWidget);
    expect(Get.parameters[Routes.sportParam], 'rowing_machine');
    expect(harness.savedSetup, isNotNull);
  });

  testWidgets('the sport pill opens the chooser in change mode', (
    tester,
  ) async {
    start();
    await tester.pumpWidget(
      app(
        initialRoute: '/start',
        pages: [
          page(Routes.workoutReady),
          GetPage<void>(
            name: Routes.workoutSportChooser,
            page: () => const Text('chooser stub'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(
      Routes.workoutReady,
      parameters: {Routes.sportParam: 'run'},
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Run'));
    await tester.pumpAndSettle();

    expect(find.text('chooser stub'), findsOneWidget);
    expect(Get.parameters['mode'], 'change');
    expect(Get.parameters['current'], 'run');
  });

  testWidgets('a sport picked in the chooser replaces the ready sport', (
    tester,
  ) async {
    start();
    await tester.pumpWidget(
      app(
        initialRoute: '/start',
        pages: [
          page(Routes.workoutReady),
          GetPage<void>(
            name: Routes.workoutSportChooser,
            page: () => const Text('chooser stub'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(
      Routes.workoutReady,
      parameters: {Routes.sportParam: 'run'},
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Run'));
    await tester.pumpAndSettle();

    Get.back<Sport>(result: sportById('rowing_machine'));
    await tester.pumpAndSettle();

    expect(find.byType(ReadyView), findsOneWidget);
    expect(Get.find<ReadyController>().sport.id, 'rowing_machine');
  });

  testWidgets('the chooser start button opens the ready route', (tester) async {
    SportChooserFixture.usual().put();
    await tester.pumpWidget(
      app(
        initialRoute: Routes.workoutSportChooser,
        pages: [
          GetPage<void>(
            name: Routes.workoutSportChooser,
            page: () => const Material(child: SportChooserView()),
          ),
          GetPage<void>(
            name: Routes.workoutReady,
            page: () => const Text('ready stub'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start run'));
    await tester.pumpAndSettle();

    expect(find.text('ready stub'), findsOneWidget);
    expect(Get.parameters[Routes.sportParam], 'run');
  });
}
