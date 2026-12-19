import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/utils/hr_zones.dart';
import 'package:heliolytics/app/core/utils/workout_hr_stats.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';

final DateTime _t0 = DateTime.utc(2026, 12, 16, 6);
const HrZoneModel _zones = HrZoneModel(maxHr: 190);

WorkoutHrSample _at(int sec, int hr) => WorkoutHrSample(
  at: _t0.add(Duration(seconds: sec)),
  hr: hr,
);

void main() {
  test('no readings give no figures', () {
    final stats = WorkoutHrStats.from(samples: const [], zones: _zones);

    expect(stats.peakBpm, isNull);
    expect(stats.avgBpm, isNull);
    expect(stats.startBpm, isNull);
    expect(stats.kcal, isNull);
    expect(stats.zoneSeconds, [0, 0, 0, 0, 0]);
  });

  test('the peak, average and start come from the readings', () {
    final stats = WorkoutHrStats.from(
      samples: [_at(0, 100), _at(1, 180), _at(2, 140)],
      zones: _zones,
    );

    expect(stats.startBpm, 100);
    expect(stats.peakBpm, 180);
    expect(stats.avgBpm, 140);
  });

  test('the peak is separate from the maximum heart rate', () {
    final stats = WorkoutHrStats.from(
      samples: [_at(0, 120), _at(1, 125)],
      zones: const HrZoneModel(maxHr: 200),
    );

    expect(stats.peakBpm, 125);
  });

  test(
    'a reading counts for the gap to the next one, at most five seconds',
    () {
      // 100 bpm is zone 1 at 190, 150 bpm is zone 3 (133 to 151).
      final stats = WorkoutHrStats.from(
        samples: [_at(0, 100), _at(3, 150), _at(60, 150)],
        zones: _zones,
      );

      // 3 s in zone 1; 5 s (not 57 s) in zone 3; the last reading counts 1 s.
      expect(stats.zoneSeconds, [3, 0, 6, 0, 0]);
    },
  );

  test('a paused minute adds no zone time', () {
    final pause = WorkoutPause(
      startedAt: _t0.add(const Duration(seconds: 2)),
      endedAt: _t0.add(const Duration(seconds: 62)),
    );
    final stats = WorkoutHrStats.from(
      samples: [_at(0, 150), _at(1, 150), _at(62, 150), _at(63, 150)],
      zones: _zones,
      pauses: [pause],
    );

    // 0-1 s, 1-2 s up to the pause, then 62-63 s and the last 1 s.
    expect(stats.zoneSeconds[2], 4);
  });

  test('a reading inside a pause counts for nothing', () {
    final pause = WorkoutPause(
      startedAt: _t0.add(const Duration(seconds: 1)),
      endedAt: _t0.add(const Duration(seconds: 30)),
    );
    final stats = WorkoutHrStats.from(
      samples: [_at(10, 150)],
      zones: _zones,
      pauses: [pause],
    );

    expect(stats.zoneSeconds, [0, 0, 0, 0, 0]);
  });

  test(
    'the last reading counts until the workout ended, up to five seconds',
    () {
      final stats = WorkoutHrStats.from(
        samples: [_at(0, 150)],
        zones: _zones,
        endedAt: _t0.add(const Duration(seconds: 3)),
      );

      expect(stats.zoneSeconds[2], 3);
    },
  );

  test('a reading below zone 1 counts as zone 1', () {
    final stats = WorkoutHrStats.from(
      samples: [_at(0, 70), _at(5, 70)],
      zones: _zones,
    );

    expect(stats.zoneSeconds[0], 6);
  });

  test('zone minutes round the seconds', () {
    const stats = WorkoutHrStats(zoneSeconds: [29, 30, 90, 600, 0]);

    expect(stats.zoneMinutes, [0, 1, 2, 10, 0]);
  });

  test('energy follows the Keytel formula for the person', () {
    const body = WorkoutBody(weightKg: 70, ageYears: 30, male: true);
    final samples = [for (var i = 0; i < 60; i++) _at(i, 140)];

    final stats = WorkoutHrStats.from(
      samples: samples,
      zones: _zones,
      body: body,
    );

    // One minute at 140 bpm: (-55.0969 + 88.326 + 13.916 + 6.051) / 4.184.
    expect(stats.kcal, 13);
  });

  test('without a body profile there is no energy', () {
    final stats = WorkoutHrStats.from(samples: [_at(0, 140)], zones: _zones);

    expect(stats.kcal, isNull);
  });
}
