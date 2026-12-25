// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/workouts/sport_history_storage.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/data/services/workouts/workout_setup_storage.dart';
import 'package:heliolytics/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/modules/workouts/views/ready_view.dart';
import 'package:heliolytics/modules/workouts/views/sport_chooser_view.dart';
import 'package:heliolytics/routes/app_pages.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../modules/workouts/support/ready_fixture.dart';
import '../modules/workouts/support/sport_chooser_fixture.dart';
import '../support/getx_test_helpers.dart';
import '../support/setup_state_support.dart';

class _MockHistory extends Mock implements SportHistoryStorage {}

class _MockAuth extends Mock implements AuthKeyStorage {}

void main() {
  setUpAll(registerReadyFallbacks);

  late ReadyHarness harness;

  void start() {
    Get.put(setupStateFor(), permanent: true);
    harness = ReadyHarness();
    Get.put<ActivitiesService>(harness.readActivities);
    Get.put<WorkoutRecorderService>(harness.recorder);
    Get.put<WorkoutSetupStorage>(harness.storage);
    Get.put<LiveHrService>(harness.liveHr);
    Get.put<BandSessionService>(harness.band);
    Get.put<ConnectivityState>(harness.connectivity);
    Get.put<HrZonesService>(harness.hrZones);
  }

  tearDown(() {
    resetGetx();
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

  testWidgets('Start records on the tap and leaves the setup pages', (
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
    expect(harness.savedSetup?.outdoor, isTrue);
    expect(harness.recorder.isRunning, isTrue);
    expect(harness.recorder.session?.sportId, 'run');

    // Minimising shows the first page, not Ready with its Start again.
    Get.back<void>();
    await tester.pumpAndSettle();
    expect(find.text('start'), findsOneWidget);
    expect(find.byType(ReadyView), findsNothing);
    expect(harness.recorder.isRunning, isTrue);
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
    expect(harness.recorder.session?.sportId, 'rowing_machine');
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

  testWidgets('changing sport from a Ready opened by the chooser switches it', (
    tester,
  ) async {
    final history = _MockHistory();
    final auth = _MockAuth();
    when(history.read).thenAnswer((_) async => null);
    when(() => history.save(any())).thenAnswer((_) async {});
    when(auth.read).thenAnswer((_) async => 'key');
    start();
    Get.put<SportHistoryStorage>(history);
    Get.put<AuthKeyStorage>(auth);
    await tester.pumpWidget(
      app(
        initialRoute: '/start',
        pages: [page(Routes.workoutSportChooser), page(Routes.workoutReady)],
      ),
    );
    await tester.pumpAndSettle();
    Get.toNamed<void>(Routes.workoutSportChooser);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Just start'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Free training'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'walk');
    await tester.pump();
    await tester.tap(find.text('Walk'));
    await tester.pump();
    await tester.tap(find.byIcon(TdIcons.arrowRightLeft).last);
    await tester.pumpAndSettle();

    expect(find.byType(ReadyView), findsOneWidget);
    expect(Get.find<ReadyController>().sport.id, 'walk');
    expect(find.text('Start walk'), findsOneWidget);
  });

  testWidgets('tapping a usual sport opens its Ready page at once', (
    tester,
  ) async {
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

    await tester.tap(find.text('Thu \u00b7 50 min'));
    await tester.pumpAndSettle();

    expect(find.text('ready stub'), findsOneWidget);
    expect(Get.parameters[Routes.sportParam], 'strength');
  });

  /// Ready for a walk while a run is being recorded, after Start was tapped.
  Future<void> startWalkOverRun(WidgetTester tester) async {
    start();
    await harness.recorder.start('run');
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
      parameters: {Routes.sportParam: 'walk'},
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start walk'));
    await tester.pumpAndSettle();
    expect(find.text('End your run?'), findsOneWidget);
    expect(harness.recorder.session?.sportId, 'run');
  }

  testWidgets('Start over a running workout asks, and can go back to it', (
    tester,
  ) async {
    await startWalkOverRun(tester);

    await tester.tap(find.text('Go to workout'));
    await tester.pumpAndSettle();

    expect(find.text('live stub'), findsOneWidget);
    expect(Get.parameters[Routes.sportParam], 'run');
    expect(harness.recorder.session?.sportId, 'run');
    expect(harness.recorder.isRunning, isTrue);
  });

  testWidgets('End it saves the running workout, then starts the new one', (
    tester,
  ) async {
    await startWalkOverRun(tester);

    await tester.tap(find.text('End it'));
    await tester.pumpAndSettle();

    expect(harness.recorder.session?.sportId, 'walk');
    final sent = verify(
      () => harness.uploader.upsert(any(), captureAny()),
    ).captured.cast<WorkoutSession>();
    expect(
      sent.any(
        (session) =>
            session.sportId == 'run' &&
            session.state == WorkoutSessionState.finished,
      ),
      isTrue,
    );
  });
}
