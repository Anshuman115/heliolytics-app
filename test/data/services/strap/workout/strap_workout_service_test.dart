import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/strap/workout/strap_workout_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';

import '../../../../support/hr_zones_support.dart';
import '../../../../support/memory_settings.dart';
import '../../../../support/scripted_strap.dart';

final _start = DateTime.utc(2026, 12, 24, 15);

/// A strap that keeps one workout as the real one does.
class _Strap {
  int? start;
  int? sport;
  bool paused = false;
  bool refuses = false;
  bool silentAfterStart = false;

  /// Active seconds of each workout it stored.
  final ended = <int>[];

  List<List<int>>? answer(List<int> p) {
    const frame = [0x14, 0x00, 0x24, 0x01, 0x00];
    int u32(int at) =>
        p[at] | p[at + 1] << 8 | p[at + 2] << 16 | p[at + 3] << 24;
    switch (p[0]) {
      case 0x06:
        final at = start;
        if (at == null) {
          return [
            [0x10, 0x06, 1, 0, 0],
          ];
        }
        return [
          frame,
          [
            0x10, 0x06, 1, 0, paused ? 3 : 1, //
            for (var i = 0; i < 4; i++) at >> 8 * i & 0xff,
            sport!,
          ],
        ];
      case 0x02:
        if (refuses) {
          return [
            [0x10, 0x02, 0x00],
          ];
        }
        sport = p[1];
        return [
          [0x10, 0x02, 1],
        ];
    }
    switch (p[1]) {
      case 0x01:
        start = u32(6);
        if (silentAfterStart) return null;
      case 0x02:
        paused = true;
      case 0x03:
        paused = false;
      case 0x04:
        if (!paused) {
          return [
            [0x10, 0x03, 0x00],
          ];
        }
        ended.add(u32(6));
        start = null;
        paused = false;
    }
    return [
      frame,
      [0x10, 0x03, 1],
    ];
  }
}

WorkoutRecording _recording({
  String sport = 'badminton',
  bool outdoor = true,
  DateTime? startedAt,
  WorkoutSessionState state = WorkoutSessionState.recording,
  int elapsed = 0,
}) => WorkoutRecording(
  session: WorkoutSession(
    sportId: sport,
    sportFamily: WorkoutSportFamily.forSport(sportById(sport)!.family),
    state: state,
    startedAt: startedAt ?? _start,
    elapsedSec: elapsed,
  ),
  zones: testHrZoneProfile,
  outdoor: outdoor,
  gpsAccuracyM: null,
  findingGps: false,
  autoPauseAfter: const Duration(minutes: 8),
  stillSince: null,
  estimateDistanceM: 0,
  estimatePaceSecPerKm: 0,
  avgPaceSecPerKm: null,
  avgBpm: null,
  kcal: null,
);

void main() {
  late _Strap strap;
  late ScriptedLink link;
  late ScriptedBand band;
  late Rx<WorkoutRecording?> recording;
  late DateTime now;

  setUp(() {
    strap = _Strap();
    link = ScriptedLink(strap.answer);
    band = ScriptedBand(link);
    recording = Rxn<WorkoutRecording>();
    now = _start.add(const Duration(seconds: 3));
  });

  void run(void Function(FakeAsync async, StrapWorkoutService service) body) =>
      fakeAsync((async) {
        final service = StrapWorkoutService(
          band: band,
          store: testSettings,
          recording: recording,
          now: () => now,
        );
        async.elapse(const Duration(seconds: 1));
        body(async, service);
        service.onClose();
        async.elapse(const Duration(minutes: 1));
      });

  void set(FakeAsync async, WorkoutRecording? value) {
    recording.value = value;
    async.elapse(const Duration(seconds: 1));
  }

  test('start, pause, resume and stop reach the strap', () {
    run((async, _) {
      set(async, _recording());
      expect(strap.sport, 92);
      expect(strap.start, _start.millisecondsSinceEpoch ~/ 1000);

      set(async, _recording(state: WorkoutSessionState.paused, elapsed: 60));
      expect(strap.paused, isTrue);
      set(async, _recording(elapsed: 60));
      expect(strap.paused, isFalse);

      set(async, _recording(state: WorkoutSessionState.finished, elapsed: 130));
      expect(strap.ended, [130]);
      expect(testSettings.getString(StrapWorkoutService.storageKey), isNull);
    });
  });

  test('a paused workout can be stopped', () {
    run((async, _) {
      set(async, _recording());
      set(async, _recording(state: WorkoutSessionState.paused, elapsed: 60));
      set(async, _recording(state: WorkoutSessionState.finished, elapsed: 60));
      expect(strap.ended, [60]);
    });
  });

  test('a workout stopped while the strap is away ends when it is back', () {
    run((async, _) {
      set(async, _recording());
      band.drop();
      set(async, _recording(state: WorkoutSessionState.finished, elapsed: 600));
      expect(strap.start, isNotNull);

      band.comeBack();
      async.elapse(const Duration(seconds: 1));
      expect(strap.ended, [600]);
    });
  });

  test('a new app run ends the strap workout of a finished phone workout', () {
    run((async, _) {
      set(async, _recording());
      band.drop();
      set(async, _recording(state: WorkoutSessionState.finished, elapsed: 600));
    });
    recording = Rxn<WorkoutRecording>();
    run((async, _) {
      band.comeBack();
      async.elapse(const Duration(seconds: 1));
      expect(strap.ended, [600]);
    });
  });

  test('a new app run without the phone workout ends the strap one', () {
    run((async, _) => set(async, _recording()));
    recording = Rxn<WorkoutRecording>();
    now = _start.add(const Duration(minutes: 5));
    run((async, service) {
      expect(strap.start, isNotNull);
      service.endOrphans();
      async.elapse(const Duration(seconds: 1));
      expect(strap.ended, [300]);
    });
  });

  test('a lost start reply does not start a second workout', () {
    strap.silentAfterStart = true;
    run((async, _) {
      set(async, _recording());
      async.elapse(StrapWorkoutService.retryAfter);
      expect(link.sent.where((s) => s.startsWith('03 01')), hasLength(1));

      set(async, _recording(state: WorkoutSessionState.finished, elapsed: 90));
      expect(strap.ended, [90]);
    });
  });

  test('a refused start is not repeated', () {
    strap.refuses = true;
    run((async, _) {
      set(async, _recording());
      set(async, _recording(elapsed: 1));
      async.elapse(const Duration(minutes: 1));
      expect(link.sent.where((s) => s.startsWith('02')), hasLength(1));
      expect(strap.start, isNull);
    });
  });

  test('a workout this app did not start is left alone', () {
    strap
      ..start = _start.millisecondsSinceEpoch ~/ 1000 - 500
      ..sport = 92;
    run((async, _) {
      set(async, _recording());
      set(async, _recording(state: WorkoutSessionState.finished, elapsed: 90));
      expect(link.sent.toSet(), {'06 00'});
    });
  });

  test('a strap reached too late leaves the workout to the phone', () {
    band.drop();
    run((async, _) {
      set(async, _recording());
      now = _start.add(const Duration(minutes: 3));
      band.comeBack();
      async.elapse(const Duration(seconds: 1));
      expect(link.sent, isEmpty);
    });
  });

  test('a stop straight after the start still ends it', () {
    run((async, _) {
      recording.value = _recording();
      recording.value = _recording(
        state: WorkoutSessionState.finished,
        elapsed: 2,
      );
      async.elapse(const Duration(seconds: 5));
      expect(strap.start, isNull);
    });
  });

  test('a second workout starts after the first has ended', () {
    run((async, _) {
      set(async, _recording());
      recording.value = _recording(
        state: WorkoutSessionState.finished,
        elapsed: 100,
      );
      now = _start.add(const Duration(seconds: 101));
      set(async, _recording(sport: 'yoga', startedAt: now));
      expect(strap.ended, [100]);
      expect(strap.sport, 60);
      expect(strap.start, now.millisecondsSinceEpoch ~/ 1000);
    });
  });

  test('deleting the running phone workout ends the strap one', () {
    run((async, _) {
      set(async, _recording());
      now = _start.add(const Duration(seconds: 40));
      set(async, null);
      expect(strap.ended, [40]);
    });
  });

  test(
    'outdoor GPS sports and sports without a strap type stay on the phone',
    () {
      run((async, _) {
        set(async, _recording(sport: 'run'));
        expect(link.sent, isEmpty);
      });
    },
  );

  test('a GPS sport recorded indoors goes to the strap', () {
    run((async, _) {
      set(async, _recording(sport: 'run', outdoor: false));
      expect(strap.sport, 1);
    });
  });
}
