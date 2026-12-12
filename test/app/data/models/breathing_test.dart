import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/breathing_day.dart';

void main() {
  group('BreathingDay', () {
    late Map<String, dynamic> json;

    setUp(() {
      json =
          jsonDecode(
                File(
                  'assets/fixtures/routes/breathing.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
    });

    test('parses last night, the personal band and the nights behind it', () {
      final day = BreathingDay.fromJson(json);

      expect(day.dayKey, '2026-12-06');
      expect(day.events, 14);
      expect(day.perHour, 2.1);
      expect(day.band!.low, 0.8);
      expect(day.band!.high, 2.4);
      expect(day.nights7, hasLength(2));
      expect(day.nights7.first.dayKey, '2026-12-05');
      expect(day.nights7.first.perHour, 1.9);
      expect(day.reason, isNull);
    });

    test('a night without a value keeps the band and the quiet nights', () {
      final noData = <String, dynamic>{
        'dayKey': '2026-12-06',
        'events': null,
        'perHour': null,
        'band': {'low': 2.5, 'high': 5.5},
        'nights7': [
          {'dayKey': '2026-12-05', 'perHour': null},
          {'dayKey': '2026-12-04', 'perHour': 2.2},
        ],
        'reason': 'no value last night',
      };

      final day = BreathingDay.fromJson(noData);

      expect(day.events, isNull);
      expect(day.perHour, isNull);
      expect(day.band!.low, 2.5);
      expect(day.band!.high, 5.5);
      expect(day.nights7.first.perHour, isNull);
      expect(day.nights7.last.perHour, 2.2);
      expect(day.reason, 'no value last night');
      expect(day.toJson(), noData);
    });

    test('a reply with only a day key keeps empty defaults', () {
      final day = BreathingDay.fromJson({'dayKey': '2026-12-06'});

      expect(day.events, isNull);
      expect(day.perHour, isNull);
      expect(day.band, isNull);
      expect(day.nights7, isEmpty);
      expect(day.reason, isNull);
    });

    test('round trips the fixture without losing a key', () {
      final day = BreathingDay.fromJson(json);

      expect(BreathingDay.fromJson(day.toJson()).toJson(), day.toJson());
    });
  });
}
