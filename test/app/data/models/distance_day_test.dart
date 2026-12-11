import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/distance_day.dart';

void main() {
  group('DistanceDay', () {
    late Map<String, dynamic> json;

    setUp(() {
      json =
          jsonDecode(
                File('assets/fixtures/routes/distance.json').readAsStringSync(),
              )
              as Map<String, dynamic>;
    });

    test('parses the total and the hours it came from', () {
      final day = DistanceDay.fromJson(json);

      expect(day.dayKey, '2026-12-06');
      expect(day.totalM, 7340);
      expect(day.strideM, 0.72);
      expect(day.routeIds, ['act_01J']);
      expect(day.hourly, hasLength(3));
      expect(day.hourly.first.hour, 17);
      expect(day.hourly.first.routeM, 5120);
      expect(day.hourly.first.stepM, 340);
      expect(day.hourly[1].routeM, 0);
    });

    test('the 30-day strip carries each day, its metres and its weight', () {
      final day = DistanceDay.fromJson(json);

      expect(day.totals30, hasLength(30));
      expect(day.totals30.first.dayKey, '2026-11-07');
      expect(day.totals30.last.dayKey, '2026-12-06');
      expect(day.totals30.last.m, 7340);
      expect(day.totals30.last.classification, DistanceDayBand.long);
      expect(
        day.totals30.map((total) => total.classification).toSet(),
        DistanceDayBand.values.toSet(),
      );
    });

    test('an unknown dot weight parses to null', () {
      final day = DistanceDay.fromJson({
        'dayKey': '2026-12-06',
        'totals30': [
          {'dayKey': '2026-12-06', 'm': 8000, 'classification': 'bogus'},
        ],
      });

      expect(day.totals30.single.classification, isNull);
    });

    test('a day with no records parses to an empty day', () {
      final day = DistanceDay.fromJson({'dayKey': '2026-12-06'});

      expect(day.totalM, isNull);
      expect(day.strideM, isNull);
      expect(day.hourly, isEmpty);
      expect(day.routeIds, isEmpty);
      expect(day.totals30, isEmpty);
    });

    test('round trips the fixture without losing a key', () {
      final day = DistanceDay.fromJson(json);

      expect(DistanceDay.fromJson(day.toJson()).toJson(), day.toJson());
    });
  });
}
