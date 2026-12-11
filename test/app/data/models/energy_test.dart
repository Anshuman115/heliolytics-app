import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/energy.dart';

void main() {
  group('EnergyDay', () {
    late Map<String, dynamic> json;

    setUp(() {
      json =
          jsonDecode(
                File('assets/fixtures/routes/energy.json').readAsStringSync(),
              )
              as Map<String, dynamic>;
    });

    test('parses the served day, splits and curve', () {
      final day = EnergyDay.fromJson(json);

      expect(day.dayKey, '2026-12-06');
      expect(day.now, 62);
      expect(day.recharged, 54);
      expect(day.drained, 26);
      expect(day.series, hasLength(288));
      expect(day.series.first.ts, DateTime.utc(2025, 12, 5, 18, 30));
      expect(day.series.last.ts, DateTime.utc(2025, 12, 6, 18, 25));
      expect(day.series.last.value, 58);
      expect(day.drainSplit?.movement, 14);
      expect(day.drainSplit?.stress, 7);
      expect(day.drainSplit?.awake, 5);
      expect(day.rechargeSplit?.sleep, 48);
      expect(day.rechargeSplit?.calmRest, 6);
      expect(day.workoutProjection?.sportId, 'run');
      expect(day.workoutProjection?.steps, 5000);
      expect(day.workoutProjection?.workoutsCounted, 5);
      expect(day.firstNight, isFalse);
    });

    test('reads the value the day woke with from the 30-day list', () {
      final day = EnergyDay.fromJson(json);

      expect(day.waking30, hasLength(30));
      expect(day.wakingToday, 88);
      expect(day.waking30.last.classification, EnergyWakingBand.full);
    });

    test('an unknown dot weight parses to null', () {
      final day = EnergyDay.fromJson({
        'dayKey': '2026-12-06',
        'waking30': [
          {'dayKey': '2026-12-06', 'value': 41, 'classification': 'bogus'},
        ],
      });

      expect(day.waking30.single.classification, isNull);
      expect(day.wakingToday, 41);
    });

    test('an absent day keeps every optional value null and empty', () {
      final day = EnergyDay.fromJson({'dayKey': '2026-12-06'});

      expect(day.now, isNull);
      expect(day.recharged, isNull);
      expect(day.drained, isNull);
      expect(day.series, isEmpty);
      expect(day.drainSplit, isNull);
      expect(day.rechargeSplit, isNull);
      expect(day.workoutProjection, isNull);
      expect(day.waking30, isEmpty);
      expect(day.wakingToday, isNull);
      expect(day.firstNight, isFalse);
      expect(day.toJson().containsKey('workoutProjection'), isFalse);
    });

    test('round trips the fixture without losing a key', () {
      final day = EnergyDay.fromJson(json);

      expect(EnergyDay.fromJson(day.toJson()).toJson(), day.toJson());
    });
  });
}
