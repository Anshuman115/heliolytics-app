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
      expect(day.totalM, 8400);
      expect(day.routeIds, ['act_01J']);
      expect(day.hourly, hasLength(16));
      expect(day.hourly.first.hour, 6);
      expect(day.hourly.first.strapM, 166);
      expect(day.hourly[1].hour, 7);
      expect(day.hourly[1].routeM, 5900);
      expect(day.hourly[1].strapM, 0);
    });

    test('the day total equals the sum of route and strap metres', () {
      final day = DistanceDay.fromJson(json);

      final sum = day.hourly.fold<double>(
        0,
        (sum, hour) => sum + hour.routeM + hour.strapM,
      );
      expect(day.totalM, sum);
      expect(day.totalM, 8400);
    });

    test('the 30-day strip carries each day, its metres and its weight', () {
      final day = DistanceDay.fromJson(json);

      expect(day.totals30, hasLength(30));
      expect(day.totals30.first.dayKey, '2026-11-07');
      expect(day.totals30.last.dayKey, '2026-12-06');
      expect(day.totals30.last.m, 8400);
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
