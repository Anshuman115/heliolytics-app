import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/widgets/chart_bounds.dart';

void main() {
  group('chartLineBounds', () {
    test('keeps a fixed frame while the readings sit well inside it', () {
      expect(
        chartLineBounds(
          [30, 40, 50],
          bandLow: 38,
          bandHigh: 48,
          minY: 18,
          maxY: 69,
        ),
        (18.0, 69.0),
      );
    });

    test('grows a fixed frame past outliers on both sides, padded', () {
      final (minY, maxY) = chartLineBounds(
        [27, 60, 90],
        bandLow: 57,
        bandHigh: 63,
        minY: 40,
        maxY: 69,
      );
      expect(minY, lessThan(27));
      expect(maxY, greaterThan(90));
    });

    test('grows a fixed frame to hold a band that leaves it', () {
      final (minY, maxY) = chartLineBounds(
        [30, 40],
        bandLow: 80,
        bandHigh: 90,
        minY: 18,
        maxY: 69,
      );
      expect(minY, 18);
      expect(maxY, greaterThan(90));
    });

    test('gives a reading on the frame edge headroom for its stroke', () {
      final (_, maxY) = chartLineBounds([50, 69], minY: 18, maxY: 69);
      expect(maxY, greaterThan(69));
    });

    test('holds every reading and the band without a frame', () {
      final (minY, maxY) = chartLineBounds([27, 90], bandLow: 57, bandHigh: 63);
      expect(minY, lessThan(27));
      expect(maxY, greaterThan(90));
    });

    test('never narrows a flat or tiny span below minSpan', () {
      final (flatMin, flatMax) = chartLineBounds([52, 52, 52]);
      expect(flatMax - flatMin, closeTo(1, 1e-9));
      expect((flatMin + flatMax) / 2, closeTo(52, 1e-9));
      final (tinyMin, tinyMax) = chartLineBounds([52, 52.1]);
      expect(tinyMax - tinyMin, greaterThanOrEqualTo(1));
    });

    test('ignores a band that is not a range and falls back with no data', () {
      final (minY, maxY) = chartLineBounds([50, 60], bandLow: 80, bandHigh: 80);
      expect(maxY, lessThan(80));
      expect(minY, lessThan(50));
      expect(chartLineBounds(const []), (0.0, 1.0));
      expect(chartLineBounds(const [], minY: 18, maxY: 69), (18.0, 69.0));
    });
  });
}
