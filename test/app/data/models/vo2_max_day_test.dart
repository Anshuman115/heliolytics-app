import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/vo2_max_day.dart';

void main() {
  group('Vo2MaxDay', () {
    late Map<String, dynamic> json;

    setUp(() {
      json =
          jsonDecode(
                File('assets/fixtures/routes/vo2max.json').readAsStringSync(),
              )
              as Map<String, dynamic>;
    });

    test('parses the value, its band and the reason it may be missing', () {
      final day = Vo2MaxDay.fromJson(json);

      expect(day.dayKey, '2026-12-06');
      expect(day.value, 46.4);
      expect(day.unit, 'ml/kg/min');
      expect(day.sourceWorkoutIds, ['act_01J']);
      expect(day.band?.label, 'Good');
      expect(day.band?.low, 42);
      expect(day.band?.high, 47);
      expect(day.reason, isNull);
    });

    test('the scale carries the caption and five bands low to top', () {
      final day = Vo2MaxDay.fromJson(json);
      final scale = day.scale!;

      expect(scale.caption, 'FOR MEN 30–39');
      expect(scale.bands, hasLength(5));
      expect(scale.bands.first.label, 'Low');
      expect(scale.bands.first.low, isNull);
      expect(scale.bands.first.high, 38);
      expect(scale.bands.map((band) => band.label), [
        'Low',
        'Fair',
        'Good',
        'Great',
        'Top',
      ]);
      expect(scale.bands.last.low, 51);
      expect(scale.bands.last.high, isNull);
    });

    test('reads the age the estimate is good for', () {
      final day = Vo2MaxDay.fromJson(json);

      expect(day.fitnessAgeYears, 34);
    });

    test('the sources are the runs behind the estimate, newest first', () {
      final day = Vo2MaxDay.fromJson(json);

      expect(day.sources, hasLength(4));
      expect(day.sources.first.dayKey, '2026-11-30');
      expect(day.sources.first.value, 46.4);
      expect(day.sources.first.sportName, 'Run');
      expect(day.sources[2].sportName, 'Brisk walk');
      expect(day.sources.last.dayKey, '2026-11-18');
    });

    test('the 30-day strip carries each day, its value and its weight', () {
      final day = Vo2MaxDay.fromJson(json);

      expect(day.totals30, hasLength(30));
      expect(day.totals30.first.dayKey, '2026-11-07');
      expect(day.totals30.last.dayKey, '2026-12-06');
      expect(day.totals30.last.value, 46.4);
      expect(day.totals30.last.classification, Vo2MaxDayWeight.carried);
      expect(
        day.totals30.where(
          (total) => total.classification == Vo2MaxDayWeight.newEstimate,
        ),
        hasLength(4),
      );
    });

    test('an unknown dot weight parses to null', () {
      final day = Vo2MaxDay.fromJson({
        'dayKey': '2026-12-06',
        'totals30': [
          {'dayKey': '2026-12-06', 'value': 46.0, 'classification': 'bogus'},
        ],
      });

      expect(day.totals30.single.classification, isNull);
    });

    test('a day with no estimate keeps the scale and drops the value', () {
      final day = Vo2MaxDay.fromJson({
        'dayKey': '2026-12-06',
        'reason': 'noEstimate',
        'scale': {
          'caption': 'FOR MEN 30–39',
          'bands': [
            {'label': 'Low', 'low': null, 'high': 38},
          ],
        },
      });

      expect(day.value, isNull);
      expect(day.band, isNull);
      expect(day.scale?.caption, 'FOR MEN 30–39');
      expect(day.scale?.bands.single.label, 'Low');
      expect(day.reason, 'noEstimate');
      expect(day.sourceWorkoutIds, isEmpty);
      expect(day.sources, isEmpty);
    });

    test('a profile that cannot place the user has no band and no scale', () {
      final day = Vo2MaxDay.fromJson({
        'dayKey': '2026-12-06',
        'value': 46.0,
        'unit': 'ml/kg/min',
        'reason': 'needsProfile',
      });

      expect(day.value, 46.0);
      expect(day.band, isNull);
      expect(day.scale, isNull);
      expect(day.fitnessAgeYears, isNull);
      expect(day.reason, 'needsProfile');
      expect(day.totals30, isEmpty);
    });

    test('round trips the fixture without losing a key', () {
      final day = Vo2MaxDay.fromJson(json);

      expect(Vo2MaxDay.fromJson(day.toJson()).toJson(), day.toJson());
    });
  });
}
