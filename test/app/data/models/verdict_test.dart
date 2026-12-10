import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/verdict.dart';

Map<String, dynamic> _dayJson() => {'dayKey': '2026-12-06'};

void main() {
  group('DayMetric.verdict', () {
    test('an absent verdict parses to null', () {
      expect(DayMetric.fromJson(_dayJson()).verdict, isNull);
    });

    test('a null verdict parses to null', () {
      final json = _dayJson()..['verdict'] = null;
      expect(DayMetric.fromJson(json).verdict, isNull);
    });

    test('Push, Train, Easy and Rest parse to their values', () {
      const expected = <String, Verdict>{
        'Push': Verdict.push,
        'Train': Verdict.train,
        'Easy': Verdict.easy,
        'Rest': Verdict.rest,
      };
      for (final entry in expected.entries) {
        final json = _dayJson()..['verdict'] = entry.key;
        expect(
          DayMetric.fromJson(json).verdict,
          entry.value,
          reason: entry.key,
        );
      }
    });

    test('an unknown verdict parses to null', () {
      final json = _dayJson()..['verdict'] = 'Bogus';
      expect(DayMetric.fromJson(json).verdict, isNull);
    });

    test('toJson writes the wire value back', () {
      final json = _dayJson()..['verdict'] = 'Train';
      expect(DayMetric.fromJson(json).toJson()['verdict'], 'Train');
    });
  });

  group('dayToneFor', () {
    test('Push, Train and a missing verdict are on days', () {
      expect(dayToneFor(Verdict.push), TdDayState.on);
      expect(dayToneFor(Verdict.train), TdDayState.on);
      expect(dayToneFor(null), TdDayState.on);
    });

    test('Easy and Rest are off days', () {
      expect(dayToneFor(Verdict.easy), TdDayState.off);
      expect(dayToneFor(Verdict.rest), TdDayState.off);
    });
  });
}
