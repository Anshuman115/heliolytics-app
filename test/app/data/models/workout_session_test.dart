import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/workout_session.dart';

void main() {
  test('WorkoutSession round trips every field', () {
    final session = WorkoutSession(
      id: 'act_01K',
      sportId: 'run',
      sportFamily: WorkoutSportFamily.distance,
      state: WorkoutSessionState.paused,
      startedAt: DateTime.utc(2026, 12, 6, 17, 31),
      endedAt: DateTime.utc(2026, 12, 6, 17, 52),
      distanceM: 1240,
      paceSecPerKm: 348,
      elapsedSec: 432,
      steps: 3020,
      plan: const WorkoutSessionPlan(
        sets: 3,
        reps: 10,
        restSec: 90,
        exercise: 'Bench press',
      ),
      events: [
        WorkoutSessionEvent(
          type: WorkoutEventType.set,
          n: 1,
          at: DateTime.utc(2026, 12, 6, 18, 2),
          reps: 10,
          kg: 40,
          durationSec: 48,
        ),
        WorkoutSessionEvent(
          type: WorkoutEventType.round,
          n: 2,
          at: DateTime.utc(2026, 12, 6, 18, 5),
        ),
      ],
      peakHrByRound: const [WorkoutRoundPeak(round: 1, bpm: 162)],
      effort: 3,
      laps: [
        WorkoutLap(
          n: 1,
          at: DateTime.utc(2026, 12, 6, 17, 36),
          distanceM: 1000,
        ),
      ],
      pauses: [
        WorkoutPause(
          startedAt: DateTime.utc(2026, 12, 6, 17, 40),
          endedAt: DateTime.utc(2026, 12, 6, 17, 41, 24),
        ),
      ],
      gps: [
        WorkoutTrackPoint(
          at: DateTime.utc(2026, 12, 6, 17, 31, 5),
          lat: 12.9716,
          lng: 77.5946,
          accM: 6,
          hr: 148,
          distanceM: 1240,
        ),
      ],
    );

    expect(
      WorkoutSession.fromJson(session.toJson()).toJson(),
      session.toJson(),
    );
  });

  test('a session the phone just started omits the values it has none of', () {
    final session = WorkoutSession(
      sportId: 'run',
      state: WorkoutSessionState.recording,
      startedAt: DateTime.utc(2026, 12, 6, 17, 31),
    );

    final json = session.toJson();

    expect(json['id'], isNull);
    expect(json['sportFamily'], isNull);
    expect(json['state'], 'recording');
    expect(json['startedAt'], '2026-12-06T17:31:00.000Z');
    expect(json['distanceM'], isNull);
    expect(json['elapsedSec'], isNull);
    expect(json['steps'], isNull);
    expect(json['plan'], isNull);
    expect(json['effort'], isNull);
    expect(json['events'], isEmpty);
    expect(json['peakHrByRound'], isEmpty);
    expect(json['laps'], isEmpty);
    expect(json['pauses'], isEmpty);
    expect(json['gps'], isEmpty);
  });

  test('the request body carries the plan, the events and the peaks', () {
    final session = WorkoutSession(
      id: 'act_01K',
      sportId: 'strength',
      sportFamily: WorkoutSportFamily.strength,
      state: WorkoutSessionState.recording,
      startedAt: DateTime.utc(2026, 12, 6, 18, 0),
      plan: const WorkoutSessionPlan(sets: 3, reps: 10, restSec: 90),
      events: [
        WorkoutSessionEvent(
          type: WorkoutEventType.set,
          n: 1,
          at: DateTime.utc(2026, 12, 6, 18, 2),
          reps: 10,
          kg: 40,
        ),
      ],
      peakHrByRound: const [WorkoutRoundPeak(round: 1, bpm: 162)],
      effort: 7,
    );

    final body = session.toRequestJson('w_01K');

    expect(body['sportFamily'], 'strength');
    expect(body['plan'], {'sets': 3, 'reps': 10, 'restSec': 90});
    expect(body['events'], [
      {
        'type': 'set',
        'n': 1,
        'at': '2026-12-06T18:02:00.000Z',
        'reps': 10,
        'kg': 40,
      },
    ]);
    expect(body['peakHrByRound'], [
      {'round': 1, 'bpm': 162},
    ]);
    expect(body['effort'], 7);
  });

  test(
    'the request body names the track points samples and carries the id',
    () {
      final session = WorkoutSession(
        id: 'act_01K',
        sportId: 'run',
        state: WorkoutSessionState.finished,
        startedAt: DateTime.utc(2026, 12, 6, 17, 31),
        endedAt: DateTime.utc(2026, 12, 6, 18, 2),
        gps: [
          WorkoutTrackPoint(
            at: DateTime.utc(2026, 12, 6, 17, 31, 5),
            lat: 12.9716,
            lng: 77.5946,
            accM: 6,
            hr: 148,
            distanceM: 1240,
          ),
        ],
      );

      final body = session.toRequestJson('w_01K');

      expect(body['clientId'], 'w_01K');
      expect(body.containsKey('id'), isFalse);
      expect(body.containsKey('gps'), isFalse);
      expect(body['state'], 'finished');
      expect(body['endedAt'], '2026-12-06T18:02:00.000Z');
      expect(body['events'], isEmpty);
      expect(body['samples'], [
        {
          'ts': '2026-12-06T17:31:05.000Z',
          'lat': 12.9716,
          'lng': 77.5946,
          'accM': 6,
          'hr': 148,
          'distanceM': 1240,
        },
      ]);
    },
  );

  test(
    'the request body sends heart-rate readings as samples, oldest first',
    () {
      final session = WorkoutSession(
        sportId: 'run',
        state: WorkoutSessionState.recording,
        startedAt: DateTime.utc(2026, 12, 6, 17, 31),
        gps: [
          WorkoutTrackPoint(
            at: DateTime.utc(2026, 12, 6, 17, 31, 5),
            lat: 12.9716,
            lng: 77.5946,
          ),
        ],
        hrSamples: [
          WorkoutHrSample(at: DateTime.utc(2026, 12, 6, 17, 31, 6), hr: 140),
          WorkoutHrSample(at: DateTime.utc(2026, 12, 6, 17, 31, 4), hr: 138),
        ],
      );

      final body = session.toRequestJson('w_01K');

      expect(body.containsKey('hrSamples'), isFalse);
      expect(body['samples'], [
        {'ts': '2026-12-06T17:31:04.000Z', 'hr': 138},
        {'ts': '2026-12-06T17:31:05.000Z', 'lat': 12.9716, 'lng': 77.5946},
        {'ts': '2026-12-06T17:31:06.000Z', 'hr': 140},
      ]);
    },
  );

  test('readings survive the phone copy, which the server body leaves out', () {
    final session = WorkoutSession(
      sportId: 'run',
      state: WorkoutSessionState.recording,
      startedAt: DateTime.utc(2026, 12, 6, 17, 31),
      hrSamples: [
        WorkoutHrSample(at: DateTime.utc(2026, 12, 6, 17, 31, 6), hr: 140),
      ],
    );

    final copy = WorkoutSession.fromJson(session.toJson());

    expect(copy.hrSamples.single.hr, 140);
    expect(copy.hrSamples.single.at, DateTime.utc(2026, 12, 6, 17, 31, 6));
  });
}
