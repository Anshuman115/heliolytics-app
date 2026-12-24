import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/data/services/workouts/workout_track_math.dart';

void main() {
  group('distance accumulation', () {
    test('accumulates distance along a fed position track', () {
      final engine = WorkoutTrackEngine();
      final start = DateTime.utc(2026, 12, 11, 9);
      engine.add(
        WorkoutPosition(
          at: start,
          lat: 12.9710,
          lng: 77.5940,
          accuracyM: 4,
        ),
        elapsedSec: 0,
      );
      engine.add(
        WorkoutPosition(
          at: start.add(const Duration(seconds: 10)),
          lat: 12.9720,
          lng: 77.5940,
          accuracyM: 4,
        ),
        elapsedSec: 10,
      );
      final update = engine.add(
        WorkoutPosition(
          at: start.add(const Duration(seconds: 20)),
          lat: 12.9730,
          lng: 77.5940,
          accuracyM: 4,
        ),
        elapsedSec: 20,
      );

      expect(update.valid, isTrue);
      expect(update.moved, isTrue);
      expect(update.distanceM, closeTo(222, 2));
      expect(update.point?.distanceM, update.distanceM);
      expect(update.paceSecPerKm, isNotNull);
    });

    test('ignores jitter smaller than the movement threshold', () {
      final engine = WorkoutTrackEngine();
      final start = DateTime.utc(2026, 12, 11, 9);
      engine.add(
        WorkoutPosition(at: start, lat: 12.9710, lng: 77.5940, accuracyM: 4),
        elapsedSec: 0,
      );
      final update = engine.add(
        WorkoutPosition(
          at: start.add(const Duration(seconds: 1)),
          lat: 12.9710,
          lng: 77.5940,
          accuracyM: 4,
        ),
        elapsedSec: 1,
      );

      expect(update.valid, isTrue);
      expect(update.moved, isFalse);
      expect(update.point, isNull);
      expect(update.distanceM, 0);
    });
  });

  group('accuracy filter and weak GPS', () {
    test('starts finding GPS until the first fix arrives', () {
      final engine = WorkoutTrackEngine();
      expect(engine.findingGps, isTrue);
      expect(engine.weakFix, isFalse);

      engine.add(
        WorkoutPosition(
          at: DateTime.utc(2026, 12, 11, 9),
          lat: 12.9710,
          lng: 77.5940,
          accuracyM: 40,
        ),
        elapsedSec: 0,
      );

      expect(engine.findingGps, isFalse);
      expect(engine.weakFix, isTrue);
      expect(engine.distanceM, 0);
    });

    test('a fix weaker than 25 m is ignored for distance and route', () {
      final engine = WorkoutTrackEngine();
      final start = DateTime.utc(2026, 12, 11, 9);
      engine.add(
        WorkoutPosition(at: start, lat: 12.9710, lng: 77.5940, accuracyM: 4),
        elapsedSec: 0,
      );
      final weak = engine.add(
        WorkoutPosition(
          at: start.add(const Duration(seconds: 10)),
          lat: 12.9720,
          lng: 77.5940,
          accuracyM: 48,
        ),
        elapsedSec: 10,
      );

      expect(weak.valid, isFalse);
      expect(weak.point, isNull);
      expect(weak.distanceM, 0);
      expect(weak.weakFix, isTrue);

      final good = engine.add(
        WorkoutPosition(
          at: start.add(const Duration(seconds: 20)),
          lat: 12.9720,
          lng: 77.5940,
          accuracyM: 25,
        ),
        elapsedSec: 20,
      );
      expect(good.valid, isTrue);
      expect(good.weakFix, isFalse);
      expect(good.distanceM, closeTo(111, 2));
    });
  });

  group('GPS jumps', () {
    final start = DateTime.utc(2026, 12, 11, 9);
    WorkoutPosition at(int sec, double metresNorth) => WorkoutPosition(
      at: start.add(Duration(seconds: sec)),
      lat: 12.9710 + metresNorth / 111320,
      lng: 77.5940,
      accuracyM: 4,
    );

    test('a jump there and back adds no distance and no route point', () {
      final engine = WorkoutTrackEngine();
      engine.add(at(0, 0), elapsedSec: 0);
      engine.add(at(1, 3), elapsedSec: 1);
      final jump = engine.add(at(2, 90), elapsedSec: 2);
      final back = engine.add(at(3, 9), elapsedSec: 3);

      expect(jump.valid, isFalse);
      expect(jump.weakFix, isFalse);
      expect(jump.point, isNull);
      expect(back.valid, isTrue);
      expect(back.distanceM, closeTo(9, 1));
    });

    test('a wrong first fix is left behind without adding distance', () {
      final engine = WorkoutTrackEngine();
      engine.add(at(0, 250), elapsedSec: 0);
      for (var sec = 1; sec <= 5; sec++) {
        final update = engine.add(at(sec, sec * 3), elapsedSec: sec);
        expect(update.valid, isFalse);
      }
      final moved = engine.add(at(6, 18), elapsedSec: 6);
      expect(moved.valid, isTrue);
      expect(moved.point, isNotNull);
      expect(moved.distanceM, 0);
      expect(engine.add(at(10, 30), elapsedSec: 10).distanceM, 12);
    });

    test('ground covered while GPS was silent still counts', () {
      final engine = WorkoutTrackEngine();
      engine.add(at(0, 0), elapsedSec: 0);
      final after = engine.add(at(60, 180), elapsedSec: 60);
      expect(after.distanceM, closeTo(180, 1));
    });

    test('a fast ride is kept, a run at that speed is not', () {
      WorkoutTrackUpdate twoSecondsAt25(String sport) {
        final engine = WorkoutTrackEngine(
          maxSpeedMps: WorkoutTrackMath.maxSpeedMps(sport),
        );
        engine.add(at(0, 0), elapsedSec: 0);
        return engine.add(at(2, 50), elapsedSec: 2);
      }

      expect(twoSecondsAt25('outdoor_cycling').distanceM, closeTo(50, 1));
      expect(twoSecondsAt25('run').distanceM, 0);
    });
  });

  group('still question and auto-pause resume', () {
    test('still time grows after the last movement and resets on movement', () {
      final engine = WorkoutTrackEngine();
      final start = DateTime.utc(2026, 12, 11, 9);
      final first = engine.add(
        WorkoutPosition(at: start, lat: 12.9710, lng: 77.5940, accuracyM: 4),
        elapsedSec: 0,
      );
      expect(first.stillSince, start);

      final still = engine.add(
        WorkoutPosition(
          at: start.add(const Duration(seconds: 30)),
          lat: 12.9710,
          lng: 77.5940,
          accuracyM: 4,
        ),
        elapsedSec: 30,
      );
      expect(still.moved, isFalse);
      expect(still.stillSince, start);

      final moved = engine.add(
        WorkoutPosition(
          at: start.add(const Duration(minutes: 8, seconds: 1)),
          lat: 12.9720,
          lng: 77.5940,
          accuracyM: 4,
        ),
        elapsedSec: 481,
      );
      expect(moved.moved, isTrue);
      expect(
        moved.stillSince,
        start.add(const Duration(minutes: 8, seconds: 1)),
      );
    });
  });

  group('steps distance', () {
    test('converts steps to distance', () {
      expect(WorkoutTrackMath.stepsDistanceM(1000), 780);
      expect(WorkoutTrackMath.stepsDistanceM(0), 0);
    });

    test('counts only steps after the first reading and while running', () {
      final counter = WorkoutStepCounter();
      expect(counter.add(5000), 0);
      expect(counter.add(5010), 10);
      counter.resetBaseline();
      expect(counter.add(5200), 10);
      expect(counter.add(5215), 25);
    });

    test('restores recorded steps across a paused baseline', () {
      final counter = WorkoutStepCounter()..restore(40);
      expect(counter.add(900), 40);
      expect(counter.add(905), 45);
    });
  });

  group('pace', () {
    test('computes average pace from distance and active time', () {
      expect(WorkoutTrackMath.paceSecPerKm(distanceM: 1000, elapsedSec: 342), 342);
      expect(WorkoutTrackMath.paceSecPerKm(distanceM: 0, elapsedSec: 10), isNull);
      expect(WorkoutTrackMath.paceSecPerKm(distanceM: 10, elapsedSec: 0), isNull);
    });

    test('restores the accumulated route distance', () {
      final engine = WorkoutTrackEngine()
        ..restore(
          route: [
            WorkoutTrackPoint(
              at: DateTime.utc(2026, 12, 11, 9),
              lat: 12.9710,
              lng: 77.5940,
              accM: 4,
              distanceM: 100,
            ),
          ],
          findingGps: false,
          accuracyM: 4,
          stillSince: DateTime.utc(2026, 12, 11, 9),
          distanceM: 100,
        );
      expect(engine.findingGps, isFalse);
      expect(engine.distanceM, 100);
    });
  });
}
