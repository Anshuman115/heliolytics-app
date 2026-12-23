import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/workout_session.dart';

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
      hrSamples: [
        WorkoutHrSample(
          at: DateTime.utc(2026, 12, 6, 17, 31, 6),
          hr: 148,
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
    expect(json['pauses'], isEmpty);
    expect(json['gps'], isEmpty);
    expect(json['hrSamples'], isEmpty);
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

  test('a stored session carrying the old workout fields still parses', () {
    final stored = WorkoutSession.fromJson({
      'id': 'act_01K',
      'sportId': 'run',
      'sportFamily': 'distance',
      'state': 'paused',
      'startedAt': '2026-12-06T17:31:00.000Z',
      'endedAt': '2026-12-06T17:52:00.000Z',
      'distanceM': 1240,
      'paceSecPerKm': 348,
      'elapsedSec': 432,
      'steps': 3020,
      'plan': {'sets': 3, 'reps': 10, 'restSec': 90, 'exercise': 'Bench press'},
      'events': [
        {
          'type': 'set',
          'n': 1,
          'at': '2026-12-06T18:02:00.000Z',
          'reps': 10,
          'kg': 40,
          'durationSec': 48,
        },
      ],
      'peakHrByRound': [
        {'round': 1, 'bpm': 162},
      ],
      'effort': 3,
      'laps': [
        {'n': 1, 'at': '2026-12-06T17:36:00.000Z', 'distanceM': 1000},
      ],
      'pauses': <Object>[],
      'gps': [
        {
          'ts': '2026-12-06T17:31:05.000Z',
          'lat': 12.9716,
          'lng': 77.5946,
          'accM': 6,
        },
      ],
    });

    expect(stored.id, 'act_01K');
    expect(stored.sportId, 'run');
    expect(stored.sportFamily, WorkoutSportFamily.distance);
    expect(stored.state, WorkoutSessionState.paused);
    expect(stored.startedAt, DateTime.utc(2026, 12, 6, 17, 31));
    expect(stored.endedAt, DateTime.utc(2026, 12, 6, 17, 52));
    expect(stored.distanceM, 1240);
    expect(stored.paceSecPerKm, 348);
    expect(stored.elapsedSec, 432);
    expect(stored.steps, 3020);
    expect(stored.pauses, isEmpty);
    expect(stored.gps.single.accM, 6);
  });
}
