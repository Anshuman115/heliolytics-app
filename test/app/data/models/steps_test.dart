import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/steps.dart';

void main() {
  group('StepsDay', () {
    late Map<String, dynamic> json;

    setUp(() {
      json =
          jsonDecode(
                File('assets/fixtures/routes/steps.json').readAsStringSync(),
              )
              as Map<String, dynamic>;
    });

    test('parses the hours, the goal and the usual count by now', () {
      final day = StepsDay.fromJson(json);

      expect(day.dayKey, '2026-12-06');
      expect(day.hourly, hasLength(24));
      expect(day.hourly[6], 120);
      expect(day.hourly[8], 880);
      expect(day.hourly.reduce((a, b) => a + b), 8590);
      expect(day.goal, 10000);
      expect(day.goalMetAt, isNull);
      expect(day.usualByNow, 6100);
      expect(day.asOfAt, DateTime.utc(2026, 12, 6, 9, 40));
    });

    test('reads the goal-met time when the server sends one', () {
      final day = StepsDay.fromJson({
        'dayKey': '2026-12-06',
        'goalMetAt': '2026-12-06T13:02:00Z',
      });

      expect(day.goalMetAt, DateTime.utc(2026, 12, 6, 13, 2));
    });

    test('the 30-day strip carries each day and its weight', () {
      final day = StepsDay.fromJson(json);

      expect(day.totals30, hasLength(30));
      expect(day.totals30.first.dayKey, '2026-11-07');
      expect(day.totals30.last.steps, 7480);
      expect(day.totals30.last.classification, StepsDayBand.close);
    });

    test('an unknown dot weight parses to null', () {
      final day = StepsDay.fromJson({
        'dayKey': '2026-12-06',
        'totals30': [
          {'dayKey': '2026-12-06', 'steps': 9000, 'classification': 'bogus'},
        ],
      });

      expect(day.totals30.single.classification, isNull);
    });

    test('a day with no records parses to empty hours and no total', () {
      final day = StepsDay.fromJson({'dayKey': '2026-12-06'});

      expect(day.hourly, isEmpty);
      expect(day.goal, isNull);
      expect(day.goalMetAt, isNull);
      expect(day.usualByNow, isNull);
      expect(day.totals30, isEmpty);
      expect(day.asOfAt, isNull);
    });

    test('round trips the fixture without losing a key', () {
      final day = StepsDay.fromJson(json);

      expect(StepsDay.fromJson(day.toJson()).toJson(), day.toJson());
    });
  });
}
