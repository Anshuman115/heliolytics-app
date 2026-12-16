// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/modules/live_glance/controllers/live_glance_controller.dart';
import 'package:heliolytics/app/modules/live_glance/views/live_glance_capsule.dart';
import 'package:heliolytics/app/modules/live_glance/views/live_glance_copy.dart';

import '../../../../support/getx_test_helpers.dart';
import '../../../../support/hr_zones_support.dart';
import '../../workouts/live_distance_test_support.dart' as live_support;
import '../live_glance_test_support.dart';

Future<LiveGlanceFixture> _pump(
  WidgetTester tester,
  LiveGlanceFixture fixture,
) async {
  Get.put<LiveGlanceController>(fixture.controller);
  fixture.init();
  addTearDown(fixture.dispose);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: tdTheme(TdMode.light, TdDayState.on),
      home: const SizedBox(
        width: 360,
        height: 760,
        child: Padding(padding: EdgeInsets.all(16), child: LiveGlanceCapsule()),
      ),
    ),
  );
  await tester.pump();
  return fixture;
}

void main() {
  setUpAll(() {
    registerFallbackValue(DateTime.utc(2026));
    registerFallbackValue(live_support.liveFallbackSession());
  });
  tearDown(resetGetx);

  testWidgets('draws nothing without a live workout', (tester) async {
    final fixture = LiveGlanceFixture.create(recording: null);
    await _pump(tester, fixture);

    expect(fixture.controller.state, LiveGlanceState.none);
    expect(find.byType(GestureDetector), findsNothing);
    expect(find.text(LiveGlanceCopy.stillGoing), findsNothing);
  });

  testWidgets('recording draws the run, its signals and the pause action', (
    tester,
  ) async {
    final fixture = LiveGlanceFixture.create(recording: glanceRecording());
    await _pump(tester, fixture);

    expect(fixture.controller.state, LiveGlanceState.recording);
    expect(find.text('Run \u00b7 24:36'), findsOneWidget);
    expect(
      find.text('5:42 /km \u00b7 152 bpm \u00b7 3.7 km to go'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(LiveGlanceCopy.pause), findsOneWidget);

    await tester.tap(find.bySemanticsLabel(LiveGlanceCopy.pause));
    verify(() => fixture.recorder.pause()).called(1);
  });

  testWidgets('paused draws the pause clock and the resume action', (
    tester,
  ) async {
    final fixture = LiveGlanceFixture.create(
      recording: glanceRecording(
        state: WorkoutSessionState.paused,
        elapsedSec: 1476,
        pauses: [
          WorkoutPause(startedAt: DateTime.utc(2026, 12, 11, 8, 58, 36)),
        ],
      ),
    );
    await _pump(tester, fixture);

    expect(fixture.controller.state, LiveGlanceState.paused);
    expect(find.text('Paused for 1:24'), findsOneWidget);
    expect(find.text('Run \u00b7 24:36'), findsOneWidget);
    expect(find.text(LiveGlanceCopy.resume), findsOneWidget);

    await tester.tap(find.text(LiveGlanceCopy.resume));
    verify(() => fixture.recorder.resume()).called(1);
  });

  testWidgets('the still question draws both answers', (tester) async {
    final fixture = LiveGlanceFixture.create(
      recording: glanceRecording(),
      asksStill: true,
    );
    await _pump(tester, fixture);

    expect(fixture.controller.state, LiveGlanceState.stillQuestion);
    expect(find.text(LiveGlanceCopy.stillGoing), findsOneWidget);
    expect(find.textContaining(LiveGlanceCopy.stillSince), findsOneWidget);

    await tester.tap(find.text(LiveGlanceCopy.keepGoing));
    verify(() => fixture.recorder.dismissStill()).called(1);
    expect(fixture.answers.dismissed, isTrue);

    await tester.tap(find.text(LiveGlanceCopy.end));
    verify(() => fixture.recorder.stopAtStill()).called(1);
  });

  testWidgets('a distance goal fills the goal bar while recording', (
    tester,
  ) async {
    final fixture = LiveGlanceFixture.create(recording: glanceRecording());
    await _pump(tester, fixture);

    final bar = find.descendant(
      of: find.byType(FractionallySizedBox),
      matching: find.byType(ColoredBox),
    );
    expect(fixture.controller.progress, closeTo(4320 / 8000, 0.0001));
    expect(bar, findsOneWidget);
  });

  testWidgets('a modes session drops pace and kilometres', (tester) async {
    final fixture = LiveGlanceFixture.create(
      recording: glanceRecording(
        sportId: 'strength',
        family: WorkoutSportFamily.strength,
        distanceM: null,
        paceSecPerKm: null,
      ),
    );
    await _pump(tester, fixture);

    expect(find.text('Strength \u00b7 24:36'), findsOneWidget);
    expect(find.text('152 bpm'), findsOneWidget);
    expect(find.byType(FractionallySizedBox), findsNothing);
  });

  testWidgets('a failed end shows the row and retries the same workout', (
    tester,
  ) async {
    final uploader = live_support.MockWorkoutSessionService();
    final triedIds = <String>[];
    var fail = false;
    when(() => uploader.upsert(any(), any())).thenAnswer((invocation) async {
      triedIds.add(invocation.positionalArguments[0] as String);
      if (fail) throw StateError('upload unavailable');
      return invocation.positionalArguments[1] as WorkoutSession;
    });
    final now = DateTime.utc(2026, 12, 11, 9);
    final recorder = WorkoutRecorderService(
      uploader: uploader,
      hrZones: resolvedHrZones(),
      fixtures: FixtureStore(bundle: live_support.bundledCapability()),
      now: () => now,
    );
    final liveHr = live_support.MockLiveHrService();
    final setupStorage = live_support.MockWorkoutSetupStorage();
    final band = live_support.MockBandSessionService();
    when(() => liveHr.state).thenReturn(
      Rx<LiveHrState>(
        LiveHrState(phase: LiveHrPhase.fresh, bpm: 152, sampledAt: now),
      ),
    );
    when(() => liveHr.startMonitoring()).thenAnswer((_) async {});
    when(() => liveHr.stopMonitoring()).thenAnswer((_) async {});
    when(() => band.savedBattery()).thenAnswer((_) async => 84);
    when(() => setupStorage.read(any())).thenAnswer((_) async => null);

    final started = await recorder.start('run');
    final clientId = started.clientId;
    await recorder.lap();
    final controller = LiveGlanceController(
      recorder: recorder,
      liveHr: liveHr,
      setupStorage: setupStorage,
      band: band,
      now: () => now,
    );

    Get.put<LiveGlanceController>(controller);
    addTearDown(controller.onClose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const SizedBox(
          width: 360,
          height: 760,
          child: Padding(
            padding: EdgeInsets.all(16),
            child: LiveGlanceCapsule(),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(controller.state, LiveGlanceState.stillQuestion);

    fail = true;
    await tester.tap(find.text(LiveGlanceCopy.end));
    await tester.pump();
    await tester.pump();

    expect(recorder.session?.state, WorkoutSessionState.finished);
    expect(recorder.notSaved.value, isTrue);
    expect(triedIds.last, clientId);
    expect(find.text(LiveGlanceCopy.notSaved), findsOneWidget);

    fail = false;
    await tester.tap(find.text(LiveGlanceCopy.retry));
    await tester.pump();

    expect(recorder.notSaved.value, isFalse);
    expect(triedIds.last, clientId);
    expect(find.text(LiveGlanceCopy.notSaved), findsNothing);
  });

  testWidgets('tapping the body opens the live page for the sport', (
    tester,
  ) async {
    final fixture = LiveGlanceFixture.create(recording: glanceRecording());
    Get.put<LiveGlanceController>(fixture.controller);
    fixture.init();

    final logged = <RouteSettings>[];
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const Padding(
          padding: EdgeInsets.all(16),
          child: LiveGlanceCapsule(),
        ),
        navigatorObservers: [_RouteSpy(logged)],
        getPages: [
          GetPage(
            name: '/workouts/live',
            page: () => const Scaffold(body: Text('live')),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Run \u00b7 24:36'));
    await tester.pumpAndSettle();

    expect(logged.map((s) => s.name), contains(startsWith('/workouts/live')));
    expect(logged.last.name, contains('sport=run'));
    expect(find.text('live'), findsOneWidget);
    fixture.dispose();
  });
}

class _RouteSpy extends NavigatorObserver {
  _RouteSpy(this.logged);

  final List<RouteSettings> logged;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previous) {
    logged.add(route.settings);
    super.didPush(route, previous);
  }
}
