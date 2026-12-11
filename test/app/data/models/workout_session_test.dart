import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/workout_session.dart';

void main() {
  test('WorkoutSession round trips every field', () {
    final session = WorkoutSession(
      id: 'act_01K',
      sportId: 'run',
      state: WorkoutSessionState.paused,
      startedAt: DateTime.utc(2026, 12, 6, 17, 31),
      endedAt: DateTime.utc(2026, 12, 6, 17, 52),
      distanceM: 1240,
      paceSecPerKm: 348,
      elapsedSec: 432,
      steps: 3020,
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
    expect(json['state'], 'recording');
    expect(json['startedAt'], '2026-12-06T17:31:00.000Z');
    expect(json['distanceM'], isNull);
    expect(json['elapsedSec'], isNull);
    expect(json['steps'], isNull);
    expect(json['laps'], isEmpty);
    expect(json['pauses'], isEmpty);
    expect(json['gps'], isEmpty);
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
}
