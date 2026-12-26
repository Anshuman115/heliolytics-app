import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/widgets/chart_bounds.dart';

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

  group('chartRuns', () {
    List<(int, int)> runs(List<double?> xs, {double maxStep = 1.5}) =>
        chartRuns(xs.length, x: (index) => xs[index], maxStep: maxStep).toList();

    test('has no run without a reading', () {
      expect(runs(const []), isEmpty);
      expect(runs(const [null, null, null]), isEmpty);
    });

    test('a single reading is a run of one', () {
      expect(runs(const [7]), [(0, 0)]);
    });

    test('nulls at both ends belong to no run', () {
      expect(runs(const [null, 1, 2, 3, null]), [(1, 3)]);
    });

    test('joins a step equal to maxStep and splits one just above it', () {
      expect(runs(const [0, 1.5, 3]), [(0, 2)]);
      expect(runs(const [0, 1.5, 3.001]), [(0, 1), (2, 2)]);
    });

    test('a step back starts a run and a repeated x does not', () {
      expect(runs(const [5, 6, 5.5, 6]), [(0, 1), (2, 3)]);
      expect(runs(const [5, 5, 6]), [(0, 2)]);
    });

    test('14 missing days stay blank as null slots or as a jump in x', () {
      expect(
        runs([
          for (var day = 0; day < 30; day++)
            day >= 8 && day < 22 ? null : day.toDouble(),
        ]),
        [(0, 7), (22, 29)],
      );
      expect(runs(const [6, 7, 22, 23]), [(0, 1), (2, 3)]);
    });

    test('an isolated middle reading is its own run', () {
      expect(runs(const [0, 1, null, 3, null, 5, 6]), [(0, 1), (3, 3), (5, 6)]);
    });

    test('reads each x once, and only as far as the run asked for', () {
      const xs = <double?>[0, 1, null, 3, 9, 10];
      final read = <int>[];
      final lazy = chartRuns(
        xs.length,
        x: (index) {
          read.add(index);
          return xs[index];
        },
        maxStep: 1.5,
      );
      expect(read, isEmpty);
      expect(lazy.first, (0, 1));
      expect(read, [0, 1, 2]);
      read.clear();
      expect(lazy.toList(), [(0, 1), (3, 3), (4, 5)]);
      expect(read, [0, 1, 2, 3, 4, 5]);
    });
  });
}
