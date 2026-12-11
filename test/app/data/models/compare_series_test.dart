import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/compare_series.dart';

void main() {
  group('CompareDay', () {
    test('round trips a day with both readings and a state', () {
      const day = CompareDay(
        dayKey: '2026-11-01',
        a: 44,
        b: 68,
        state: CompareDayState.together,
      );

      expect(CompareDay.fromJson(day.toJson()).toJson(), day.toJson());
    });

    test('keeps a missing reading null and a missing state null', () {
      final day = CompareDay.fromJson({'dayKey': '2026-11-02', 'b': 71.5});

      expect(day.a, isNull);
      expect(day.b, 71.5);
      expect(day.state, isNull);
      expect(day.toJson(), {'dayKey': '2026-11-02', 'a': null, 'b': 71.5});
    });

    test('an unknown state reads as null instead of failing the day', () {
      final day = CompareDay.fromJson({
        'dayKey': '2026-11-03',
        'state': 'both',
      });

      expect(day.state, isNull);
    });

    test('every served state has a matching enum value', () {
      expect(CompareDayState.fromWire('together'), CompareDayState.together);
      expect(CompareDayState.fromWire('mixed'), CompareDayState.mixed);
      expect(CompareDayState.fromWire('apart'), CompareDayState.apart);
      expect(CompareDayState.fromWire('Together'), isNull);
      expect(CompareDayState.fromWire(null), isNull);
    });
  });

  group('CompareSeries', () {
    test('round trips the served series', () {
      const series = CompareSeries(
        range: 'month',
        metrics: ['hrv', 'sleepScore'],
        sharedDays: 2,
        movedTogetherDays: 1,
        link: CompareLink.strong,
        series: [
          CompareDay(
            dayKey: '2026-11-01',
            a: 44,
            b: 68,
            state: CompareDayState.together,
          ),
          CompareDay(
            dayKey: '2026-11-02',
            a: 47,
            b: 60,
            state: CompareDayState.mixed,
          ),
        ],
      );

      expect(CompareSeries.fromJson(series.toJson()).toJson(), series.toJson());
    });

    test('reads every day in the order the server sends them', () {
      final series = CompareSeries.fromJson({
        'range': 'week',
        'metrics': ['hrv', 'sleepScore'],
        'sharedDays': 3,
        'series': [
          {'dayKey': '2026-11-28', 'a': 48, 'b': 79, 'state': 'together'},
          {'dayKey': '2026-11-29', 'b': 74, 'state': 'mixed'},
          {'dayKey': '2026-11-30', 'a': 51, 'state': 'apart'},
        ],
      });

      expect(series.length, 3);
      expect(series.dayAt(0)?.dayKey, '2026-11-28');
      expect(series.dayAt(1)?.a, isNull);
      expect(series.dayAt(2)?.state, CompareDayState.apart);
      expect(series.dayAt(3), isNull);
      expect(series.dayAt(-1), isNull);
    });

    test('a series without the served count has no number to draw', () {
      final series = CompareSeries.fromJson({
        'range': 'week',
        'metrics': ['hrv', 'sleepScore'],
        'sharedDays': 4,
        'series': [
          {'dayKey': '2026-11-28', 'a': 48, 'b': 79, 'state': 'together'},
          {'dayKey': '2026-11-29', 'a': 47, 'b': 72, 'state': 'together'},
          {'dayKey': '2026-11-30', 'a': 51, 'b': 60, 'state': 'mixed'},
        ],
      });

      expect(series.movedTogetherDays, isNull);
      expect(series.movedTogetherShare, isNull);
    });

    test('the served count covers days the series trims', () {
      final series = CompareSeries.fromJson({
        'range': 'month',
        'metrics': ['hrv', 'sleepScore'],
        'sharedDays': 30,
        'movedTogetherDays': 23,
        'link': 'strong',
        'series': [
          {'dayKey': '2026-11-29', 'a': 51, 'b': 76, 'state': 'together'},
        ],
      });

      expect(series.length, 1);
      expect(series.movedTogetherDays, 23);
      expect(series.link, CompareLink.strong);
      expect(series.movedTogetherShare, closeTo(0.77, 0.01));
    });

    test('an unknown link reads as null', () {
      final series = CompareSeries.fromJson({
        'range': 'month',
        'metrics': ['hrv', 'sleepScore'],
        'sharedDays': 30,
        'link': 'very strong',
      });

      expect(series.link, isNull);
    });

    test('no shared day means no overlap and no share', () {
      const series = CompareSeries(
        range: 'month',
        metrics: ['hrv', 'vo2max'],
        sharedDays: 0,
      );

      expect(series.hasOverlap, isFalse);
      expect(series.link, isNull);
      expect(series.movedTogetherShare, isNull);
    });

    test('the link values match the server spellings', () {
      expect(CompareLink.strong.wire, 'strong');
      expect(CompareLink.some.wire, 'some');
      expect(CompareLink.weak.wire, 'weak');
    });
  });

  group('CompareRange', () {
    test('a range counts back from its last day', () {
      expect(CompareRange.day.fromDayKey('2026-11-30'), '2026-11-30');
      expect(CompareRange.week.fromDayKey('2026-11-30'), '2026-11-24');
      expect(CompareRange.month.fromDayKey('2026-11-30'), '2026-11-01');
      expect(CompareRange.sixMonths.fromDayKey('2026-11-30'), '2026-06-04');
      expect(CompareRange.year.fromDayKey('2026-11-30'), '2025-12-01');
    });

    test('the route values match the server spellings', () {
      expect(CompareRange.day.wire, 'day');
      expect(CompareRange.week.wire, 'week');
      expect(CompareRange.month.wire, 'month');
      expect(CompareRange.sixMonths.wire, '6m');
      expect(CompareRange.year.wire, 'year');
    });
  });
}
