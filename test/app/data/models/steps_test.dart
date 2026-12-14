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
                File('test/contract_fixtures/live/steps.json').readAsStringSync(),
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
      expect(day.totals30.last.steps, 8590);
      expect(day.totals30.last.classification, StepsDayBand.close);
    });

    test(
      'the served day total matches the hours and the strap is untouched',
      () {
        final day = StepsDay.fromJson(json);

        expect(day.totals30.last.steps, day.hourly.reduce((a, b) => a + b));
        expect(day.hourly.sublist(16).every((v) => v == 0), isTrue);
      },
    );

    test('a live day with no steps parses as served: empty hours, nulls', () {
      final day = StepsDay.fromJson({
        'dayKey': '2026-12-06',
        'hourly': <int>[],
        'goal': 10000,
        'goalMetAt': null,
        'usualByNow': 6100,
        'totals30': <Object>[],
        'asOfAt': null,
      });

      expect(day.hourly, isEmpty);
      expect(day.goal, 10000);
      expect(day.asOfAt, isNull);
      expect(day.toJson()['asOfAt'], isNull);
      expect(day.toJson().containsKey('goalMetAt'), isTrue);
    });

    test('no saved goal serves null goal and days without a weight', () {
      final day = StepsDay.fromJson({
        'dayKey': '2026-12-06',
        'hourly': List<int>.filled(24, 0),
        'goal': null,
        'goalMetAt': null,
        'usualByNow': null,
        'totals30': [
          {'dayKey': '2026-12-06', 'steps': 900},
        ],
        'asOfAt': '2026-12-06T09:40:00Z',
      });

      expect(day.goal, isNull);
      expect(day.usualByNow, isNull);
      expect(day.totals30.single.classification, isNull);
      expect(
        day.totals30.single.toJson().containsKey('classification'),
        isFalse,
      );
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
