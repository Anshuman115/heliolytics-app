import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/breathing_day.dart';

void main() {
  group('BreathingDay', () {
    late Map<String, dynamic> json;

    setUp(() {
      json = <String, dynamic>{
        'dayKey': '2026-12-06',
        'events': 14,
        'perHour': 2.1,
        'band': {'low': 0.8, 'high': 2.4},
        'nights7': [
          {'dayKey': '2026-11-30', 'perHour': 1.8},
          {'dayKey': '2026-12-01', 'perHour': 2.2},
          {'dayKey': '2026-12-02', 'perHour': 2.0},
          {'dayKey': '2026-12-03', 'perHour': 1.7},
          {'dayKey': '2026-12-04', 'perHour': 2.2},
          {'dayKey': '2026-12-05', 'perHour': 1.9},
          {'dayKey': '2026-12-06', 'perHour': 2.1},
        ],
        'reason': null,
      };
    });

    test('parses last night, the personal band and the nights behind it', () {
      final day = BreathingDay.fromJson(json);

      expect(day.dayKey, '2026-12-06');
      expect(day.events, 14);
      expect(day.perHour, 2.1);
      expect(day.band!.low, 0.8);
      expect(day.band!.high, 2.4);
      expect(day.nights7, hasLength(7));
      expect(day.nights7.first.dayKey, '2026-11-30');
      expect(day.nights7.last.dayKey, '2026-12-06');
      expect(day.nights7.last.perHour, 2.1);
      expect(day.reason, isNull);
    });

    test('a night without a value keeps the band and the quiet nights', () {
      final noData = <String, dynamic>{
        'dayKey': '2026-12-06',
        'events': null,
        'perHour': null,
        'band': {'low': 2.5, 'high': 5.5},
        'nights7': [
          {'dayKey': '2026-11-30', 'perHour': null},
          {'dayKey': '2026-12-01', 'perHour': 2.0},
          {'dayKey': '2026-12-02', 'perHour': 2.1},
          {'dayKey': '2026-12-03', 'perHour': 2.0},
          {'dayKey': '2026-12-04', 'perHour': 2.2},
          {'dayKey': '2026-12-05', 'perHour': 2.1},
          {'dayKey': '2026-12-06', 'perHour': 2.2},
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
