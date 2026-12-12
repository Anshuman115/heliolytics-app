import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/modules/live_glance/controllers/live_glance_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../live_glance_test_support.dart';

void main() {
  setUpAll(() => registerFallbackValue(DateTime.utc(2026)));

  group('state', () {
    test('none without a recording', () {
      final harness = LiveGlanceFixture.create();
      expect(harness.controller.state, LiveGlanceState.none);
    });

    test('none once the workout has finished', () {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(state: WorkoutSessionState.finished),
      );
      expect(harness.controller.state, LiveGlanceState.none);
    });

    test('recording while the workout runs', () {
      final harness = LiveGlanceFixture.create(recording: glanceRecording());
      expect(harness.controller.state, LiveGlanceState.recording);
    });

    test('paused while the user has paused', () {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(state: WorkoutSessionState.paused),
      );
      expect(harness.controller.state, LiveGlanceState.paused);
    });

    test('the still question outranks recording', () {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(),
        asksStill: true,
      );
      expect(harness.controller.state, LiveGlanceState.stillQuestion);
    });

    test('a dismissed still question goes back to recording', () {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(),
        asksStill: true,
      );
      harness.controller.keepGoing();
      harness.answers.asksStill = false;

      expect(harness.controller.state, LiveGlanceState.recording);
    });

    test('the state follows the recording as it changes', () {
      final harness = LiveGlanceFixture.create(recording: glanceRecording());
      expect(harness.controller.state, LiveGlanceState.recording);

      harness.recording.value = glanceRecording(
        state: WorkoutSessionState.paused,
      );
      expect(harness.controller.state, LiveGlanceState.paused);

      harness.recording.value = null;
      expect(harness.controller.state, LiveGlanceState.none);
    });
  });

  group('load', () {
    test('reads the goal and the strap battery', () async {
      final harness = LiveGlanceFixture.create(recording: glanceRecording());

      await harness.controller.load();

      verify(() => harness.setupStorage.read('run')).called(1);
      expect(harness.controller.batteryPercent.value, 84);
      expect(harness.controller.kmGoal, 8);
    });

    test('a failed setup read leaves the glance without a goal', () async {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(),
        setupReadFails: true,
      );

      await harness.controller.load();

      expect(harness.controller.kmGoal, isNull);
      expect(harness.controller.progress, isNull);
      expect(harness.controller.batteryPercent.value, 84);
    });

    test('a late read of the old workout cannot set the goal', () async {
      final harness = LiveGlanceFixture.create(recording: glanceRecording());
      final runRead = Completer<WorkoutSetup?>();
      final walkRead = Completer<WorkoutSetup?>();
      when(
        () => harness.setupStorage.read('run'),
      ).thenAnswer((_) => runRead.future);
      when(
        () => harness.setupStorage.read('walk'),
      ).thenAnswer((_) => walkRead.future);

      final firstLoad = harness.controller.load();
      harness.recording.value = glanceRecording(
        sportId: 'walk',
        elapsedSec: 1400,
      );
      final secondLoad = harness.controller.load();

      expect(harness.controller.kmGoal, isNull);

      walkRead.complete(
        const WorkoutSetup(goal: DistanceGoal.distance, distanceM: 8000),
      );
      await secondLoad;
      expect(harness.controller.kmGoal, 8);

      runRead.complete(
        const WorkoutSetup(goal: DistanceGoal.distance, distanceM: 5000),
      );
      await firstLoad;

      expect(harness.controller.kmGoal, 8);
    });

    test('a second run of the same sport reads its own goal', () async {
      final harness = LiveGlanceFixture.create(recording: glanceRecording());
      var reads = 0;
      when(() => harness.setupStorage.read('run')).thenAnswer((_) async {
        reads++;
        return reads == 1
            ? const WorkoutSetup(goal: DistanceGoal.distance, distanceM: 5000)
            : const WorkoutSetup(goal: DistanceGoal.distance, distanceM: 8000);
      });

      await harness.controller.load();
      expect(harness.controller.kmGoal, 5);

      harness.recording.value = glanceRecording(elapsedSec: 1300);
      await harness.controller.load();

      expect(harness.controller.kmGoal, 8);
      verify(() => harness.setupStorage.read('run')).called(2);
    });

    test('a failed read is retried on the next recording change', () async {
      final harness = LiveGlanceFixture.create(recording: glanceRecording());
      var fail = true;
      when(() => harness.setupStorage.read('run')).thenAnswer((_) async {
        if (fail) throw StateError('storage unavailable');
        return const WorkoutSetup(goal: DistanceGoal.distance, distanceM: 8000);
      });
      harness.init();
      addTearDown(harness.dispose);
      await Future<void>.delayed(Duration.zero);

      expect(harness.controller.kmGoal, isNull);

      fail = false;
      harness.recording.value = glanceRecording(
        state: WorkoutSessionState.paused,
      );
      await Future<void>.delayed(Duration.zero);

      expect(harness.controller.kmGoal, 8);
    });

    test('a missing battery is left out', () async {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(),
        battery: null,
      );

      await harness.controller.load();

      expect(harness.controller.batteryPercent.value, isNull);
    });
  });

  group('getters', () {
    test('a distance run draws the live numbers', () async {
      final harness = LiveGlanceFixture.create(recording: glanceRecording());
      await harness.controller.load();
      final controller = harness.controller;

      expect(controller.sportId, 'run');
      expect(controller.family, SportFamily.distance);
      expect(controller.liveRoute, Routes.workoutLive);
      expect(controller.elapsedSec, 1476);
      expect(controller.paceSecPerKm, 342);
      expect(controller.bpm, 152);
      expect(controller.avgBpm, 148);
      expect(controller.kcal, 238);
      expect(controller.kmDone, 4);
      expect(controller.kmGoal, 8);
      expect(controller.kmToGoM, 3680);
      expect(controller.progress, closeTo(0.54, 0.0001));
      expect(controller.pausedSec, 0);
      expect(controller.startedAt, isNotNull);
      expect(controller.stillSince, isNotNull);
    });

    test('a modes workout draws no pace and no km goal', () async {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(
          sportId: 'strength',
          family: WorkoutSportFamily.strength,
          distanceM: null,
          paceSecPerKm: null,
        ),
      );
      await harness.controller.load();
      final controller = harness.controller;

      expect(controller.family, SportFamily.strengthIntervals);
      expect(controller.liveRoute, Routes.workoutLiveModes);
      expect(controller.paceSecPerKm, isNull);
      expect(controller.kmGoal, isNull);
      expect(controller.kmToGoM, isNull);
      expect(controller.progress, isNull);
      expect(controller.kmDone, 0);
    });

    test('a run without a distance goal has no goal numbers', () async {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(),
        setup: const WorkoutSetup(goal: DistanceGoal.none),
      );
      await harness.controller.load();
      final controller = harness.controller;

      expect(controller.kmGoal, isNull);
      expect(controller.kmToGoM, isNull);
      expect(controller.progress, isNull);
      expect(controller.kmDone, 4);
    });

    test('no live heart rate leaves bpm empty', () {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(),
        bpm: null,
      );
      expect(harness.controller.bpm, isNull);
    });

    test('a weak fix takes distance and pace from steps', () async {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(gpsAccuracyM: 40),
      );
      await harness.controller.load();
      final controller = harness.controller;

      expect(controller.paceSecPerKm, 350);
      expect(controller.kmDone, 4);
    });

    test('finding a fix also takes pace from steps', () {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(gpsAccuracyM: null, findingGps: true),
      );
      expect(harness.controller.paceSecPerKm, 350);
    });

    test('a run past the goal stops at zero left and full progress', () async {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(distanceM: 8200),
      );
      await harness.controller.load();
      final controller = harness.controller;

      expect(controller.kmToGoM, 0);
      expect(controller.progress, 1.0);
    });

    test('elapsed follows the recorder while recording', () {
      final harness = LiveGlanceFixture.create(recording: glanceRecording());
      harness.answers.elapsedNow = 1500;

      expect(harness.controller.elapsedSec, 1500);
    });

    test('elapsed freezes while paused and the pause counts', () {
      final clock = GlanceClock();
      final harness = LiveGlanceFixture.create(
        clock: clock,
        recording: glanceRecording(
          clock: clock,
          state: WorkoutSessionState.paused,
          pauses: [
            WorkoutPause(
              startedAt: clock.now.subtract(const Duration(seconds: 84)),
            ),
          ],
        ),
      );

      expect(harness.controller.elapsedSec, 1476);
      expect(harness.controller.pausedSec, 84);
    });

    test('no recording leaves every getter empty', () {
      final harness = LiveGlanceFixture.create(bpm: null);
      final controller = harness.controller;

      expect(controller.sportId, isNull);
      expect(controller.family, isNull);
      expect(controller.liveRoute, isNull);
      expect(controller.elapsedSec, 0);
      expect(controller.paceSecPerKm, isNull);
      expect(controller.bpm, isNull);
      expect(controller.kmDone, 0);
      expect(controller.kmGoal, isNull);
      expect(controller.progress, isNull);
      expect(controller.pausedSec, 0);
      expect(controller.stillSince, isNull);
    });
  });

  group('actions', () {
    test('pause reaches the recorder', () async {
      final harness = LiveGlanceFixture.create(recording: glanceRecording());

      await harness.controller.pause();

      verify(() => harness.recorder.pause()).called(1);
    });

    test('resume reaches the recorder', () async {
      final harness = LiveGlanceFixture.create(recording: glanceRecording());

      await harness.controller.resume();

      verify(() => harness.recorder.resume()).called(1);
    });

    test('lap reaches the recorder', () async {
      final harness = LiveGlanceFixture.create(recording: glanceRecording());

      await harness.controller.lap();

      verify(() => harness.recorder.lap()).called(1);
    });

    test('end at still reaches the recorder', () async {
      final harness = LiveGlanceFixture.create(recording: glanceRecording());

      await harness.controller.endAtStill();

      verify(() => harness.recorder.stopAtStill()).called(1);
    });

    test('keep going dismisses the still question', () {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(),
        asksStill: true,
      );

      harness.controller.keepGoing();

      verify(() => harness.recorder.dismissStill()).called(1);
      expect(harness.answers.dismissed, isTrue);
    });

    test('a failed end is retried by the capsule action', () async {
      final harness = LiveGlanceFixture.create(recording: glanceRecording());
      harness.answers.notSaved.value = true;

      expect(harness.controller.notSaved, isTrue);

      await harness.controller.retry();

      verify(() => harness.recorder.retryUpload()).called(1);
    });
  });

  group('ticker', () {
    test('ticks once a second while recording and moves elapsed', () {
      fakeAsync((async) {
        final harness = LiveGlanceFixture.create(recording: glanceRecording());
        harness.init();

        harness.answers.elapsedNow = 1477;
        async.elapse(const Duration(seconds: 3));

        expect(harness.controller.tick.value, 3);
        expect(harness.controller.elapsedSec, 1477);
        harness.dispose();
      });
    });

    test('does not tick without a recording', () {
      fakeAsync((async) {
        final harness = LiveGlanceFixture.create();
        harness.init();

        async.elapse(const Duration(seconds: 3));

        expect(harness.controller.tick.value, 0);
        harness.dispose();
      });
    });

    test('while paused the clock ticks but elapsed stays frozen', () {
      fakeAsync((async) {
        final harness = LiveGlanceFixture.create(recording: glanceRecording());
        harness.init();
        async.elapse(const Duration(seconds: 1));

        harness.recording.value = glanceRecording(
          state: WorkoutSessionState.paused,
        );
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 3));

        expect(harness.controller.tick.value, 4);
        expect(harness.controller.elapsedSec, 1476);
        harness.dispose();
      });
    });

    test('stops once the workout finishes', () {
      fakeAsync((async) {
        final harness = LiveGlanceFixture.create(recording: glanceRecording());
        harness.init();
        async.elapse(const Duration(seconds: 1));

        harness.recording.value = glanceRecording(
          state: WorkoutSessionState.finished,
        );
        async.flushMicrotasks();
        final ticks = harness.controller.tick.value;
        async.elapse(const Duration(seconds: 3));

        expect(harness.controller.tick.value, ticks);
        harness.dispose();
      });
    });

    test('a workout started later begins ticking', () {
      fakeAsync((async) {
        final harness = LiveGlanceFixture.create();
        harness.init();
        async.elapse(const Duration(seconds: 2));
        expect(harness.controller.tick.value, 0);

        harness.recording.value = glanceRecording();
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 2));

        expect(harness.controller.tick.value, 2);
        harness.dispose();
      });
    });
  });
}
