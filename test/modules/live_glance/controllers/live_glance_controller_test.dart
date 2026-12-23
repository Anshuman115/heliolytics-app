import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/modules/live_glance/controllers/live_glance_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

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

  group('battery', () {
    test('reads the strap battery', () async {
      final harness = LiveGlanceFixture.create(recording: glanceRecording());
      harness.init();
      addTearDown(harness.dispose);

      await pumpEventQueue();

      expect(harness.controller.batteryPercent.value, 84);
    });

    test('a missing battery is left out', () async {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(),
        battery: null,
      );
      harness.init();
      addTearDown(harness.dispose);

      await pumpEventQueue();

      expect(harness.controller.batteryPercent.value, isNull);
    });
  });

  group('getters', () {
    test('a distance run draws the live numbers', () {
      final harness = LiveGlanceFixture.create(recording: glanceRecording());
      final controller = harness.controller;

      expect(controller.sportId, 'run');
      expect(controller.family, SportFamily.distance);
      expect(controller.liveRoute, Routes.workoutLive);
      expect(controller.elapsedSec, 1476);
      expect(controller.paceSecPerKm, 342);
      expect(controller.bpm, 152);
      expect(controller.avgBpm, 148);
      expect(controller.kcal, 238);
      expect(controller.pausedSec, 0);
      expect(controller.startedAt, isNotNull);
      expect(controller.stillSince, isNotNull);
    });

    test('a modes workout draws no pace', () {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(
          sportId: 'strength',
          family: WorkoutSportFamily.strength,
          distanceM: null,
          paceSecPerKm: null,
        ),
      );
      final controller = harness.controller;

      expect(controller.family, SportFamily.strengthIntervals);
      expect(controller.liveRoute, Routes.workoutLiveModes);
      expect(controller.paceSecPerKm, isNull);
    });

    test('no live heart rate leaves bpm empty', () {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(),
        bpm: null,
      );
      expect(harness.controller.bpm, isNull);
    });

    test('a stale heart rate leaves bpm empty', () async {
      final harness = LiveGlanceFixture.create(recording: glanceRecording());
      harness.init();
      addTearDown(harness.dispose);
      expect(harness.controller.bpm, 152);

      harness.live.value = const LiveHrState(
        phase: LiveHrPhase.stale,
        bpm: 152,
      );
      await pumpEventQueue();

      expect(harness.controller.bpm, isNull);
    });

    test('a weak fix takes pace from steps', () {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(gpsAccuracyM: 40),
      );
      expect(harness.controller.paceSecPerKm, 350);
    });

    test('finding a fix also takes pace from steps', () {
      final harness = LiveGlanceFixture.create(
        recording: glanceRecording(gpsAccuracyM: null, findingGps: true),
      );
      expect(harness.controller.paceSecPerKm, 350);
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
      expect(controller.avgBpm, isNull);
      expect(controller.kcal, isNull);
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
