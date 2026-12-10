import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/trend_bands.dart';

void main() {
  group('trendBand Temp', () {
    test('0.5 is in range, above it is high and below is low', () {
      expect(trendBand(BandedMetric.temp, 0.5), TrendBand.good);
      expect(trendBand(BandedMetric.temp, -0.5), TrendBand.good);
      expect(trendBand(BandedMetric.temp, 0), TrendBand.good);
      expect(trendBand(BandedMetric.temp, 0.51), TrendBand.fair);
      expect(trendBand(BandedMetric.temp, -0.51), TrendBand.low);
    });

    test('a null deviation stays null', () {
      expect(trendBand(BandedMetric.temp, null), isNull);
    });
  });

  group('trendBand Load', () {
    test('14 is hard, 7 is steady and below 7 is easy', () {
      expect(trendBand(BandedMetric.load, 14), TrendBand.good);
      expect(trendBand(BandedMetric.load, 13.99), TrendBand.fair);
      expect(trendBand(BandedMetric.load, 7), TrendBand.fair);
      expect(trendBand(BandedMetric.load, 6.99), TrendBand.low);
      expect(trendBand(BandedMetric.load, 0), TrendBand.low);
    });

    test('a null load is a day without training and counts as zero', () {
      expect(trendBand(BandedMetric.load, null), TrendBand.low);
    });
  });

  group('trendBand Calories', () {
    test('500 is a big day, 300 is in the middle and below is low', () {
      expect(trendBand(BandedMetric.calories, 500), TrendBand.good);
      expect(trendBand(BandedMetric.calories, 499.99), TrendBand.fair);
      expect(trendBand(BandedMetric.calories, 300), TrendBand.fair);
      expect(trendBand(BandedMetric.calories, 299.99), TrendBand.low);
    });

    test('a null total is a day without a workout and counts as zero', () {
      expect(trendBand(BandedMetric.calories, null), TrendBand.low);
    });
  });

  group('trendBand sleep minutes', () {
    test('480 and 420 are the edges for sleep hrs and in bed', () {
      for (final metric in [BandedMetric.sleepHrs, BandedMetric.inBed]) {
        expect(trendBand(metric, 480), TrendBand.good);
        expect(trendBand(metric, 479.99), TrendBand.fair);
        expect(trendBand(metric, 420), TrendBand.fair);
        expect(trendBand(metric, 419.99), TrendBand.low);
        expect(trendBand(metric, null), isNull);
      }
    });
  });

  group('countBands', () {
    test('a null temp night is skipped', () {
      final counts = countBands(BandedMetric.temp, [0.1, 0.6, -0.6, null]);

      expect(counts.good, 1);
      expect(counts.fair, 1);
      expect(counts.low, 1);
    });

    test('a null load day counts as a low day', () {
      final counts = countBands(BandedMetric.load, [null, 14, 7, 6.9]);

      expect(counts.good, 1);
      expect(counts.fair, 1);
      expect(counts.low, 2);
    });
  });

  group('avgHrChip', () {
    test('5 bpm from the 30-day mean is normal on both sides', () {
      expect(avgHrChip(65, 60), AvgHrChip.normal);
      expect(avgHrChip(55, 60), AvgHrChip.normal);
      expect(avgHrChip(65.01, 60), AvgHrChip.high);
      expect(avgHrChip(54.99, 60), AvgHrChip.low);
    });

    test('a missing day value or mean gives no chip', () {
      expect(avgHrChip(null, 60), isNull);
      expect(avgHrChip(68, null), isNull);
    });
  });

  group('efficiencyChip', () {
    test('85 is good, 75 is fair and below 75 is low', () {
      expect(efficiencyChip(85), EfficiencyChip.good);
      expect(efficiencyChip(84.99), EfficiencyChip.fair);
      expect(efficiencyChip(75), EfficiencyChip.fair);
      expect(efficiencyChip(74.99), EfficiencyChip.low);
    });

    test('a missing value gives no chip', () {
      expect(efficiencyChip(null), isNull);
    });
  });

  group('sixMonthDots', () {
    test('180 values fold into 12 buckets oldest first', () {
      final values = [
        for (var index = 0; index < 180; index++) index.toDouble(),
      ];

      final dots = sixMonthDots(BandedMetric.load, values);

      expect(dots, hasLength(12));
      expect(dots.first, TrendBand.fair);
      expect(dots[1], TrendBand.good);
      expect(dots.last, TrendBand.good);
    });

    test('each bucket takes the mean of its 15 days', () {
      final values = [
        for (var index = 0; index < 180; index++) index < 15 ? 0.1 : 0.9,
      ];

      final dots = sixMonthDots(BandedMetric.temp, values);

      expect(dots.first, TrendBand.good);
      expect(dots[1], TrendBand.fair);
    });

    test('a gap inside a bucket is left out for temp', () {
      final values = <double?>[
        for (var index = 0; index < 5; index++) 0.2,
        for (var index = 0; index < 10; index++) null,
        for (var index = 0; index < 165; index++) null,
      ];

      final dots = sixMonthDots(BandedMetric.temp, values);

      expect(dots.first, TrendBand.good);
      expect(dots[1], isNull);
      expect(dots.last, isNull);
    });

    test('a gap inside a bucket counts as zero for load', () {
      final values = <double?>[
        for (var index = 0; index < 15; index++) null,
        for (var index = 0; index < 15; index++) 21,
        for (var index = 0; index < 150; index++) null,
      ];

      final dots = sixMonthDots(BandedMetric.load, values);

      expect(dots.first, TrendBand.low);
      expect(dots[1], TrendBand.good);
      expect(dots[2], TrendBand.low);
    });

    test('a bucket with no value at all stays null for temp', () {
      final dots = sixMonthDots(BandedMetric.temp, const []);

      expect(dots, hasLength(12));
      expect(dots.every((band) => band == null), isTrue);
    });
  });
}
