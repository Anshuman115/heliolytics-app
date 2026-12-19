import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/utils/hr_zones.dart';

List<(int, int?)> _ranges(HrZoneModel model) => [
  for (var zone = 1; zone <= 5; zone++)
    (model.startBpm(zone), model.endBpm(zone)),
];

void main() {
  group('HrZoneModel', () {
    test('at 190 the zones are 95-113, 114-132, 133-151, 152-170, 171+', () {
      expect(_ranges(const HrZoneModel(maxHr: 190)), [
        (95, 113),
        (114, 132),
        (133, 151),
        (152, 170),
        (171, null),
      ]);
    });

    test('at 195 the zones are 98-116, 117-136, 137-155, 156-175, 176+', () {
      expect(_ranges(const HrZoneModel(maxHr: 195)), [
        (98, 116),
        (117, 136),
        (137, 155),
        (156, 175),
        (176, null),
      ]);
    });

    test('a bpm on a boundary belongs to the higher zone', () {
      const model = HrZoneModel(maxHr: 190);

      expect(model.zoneOf(113), 1);
      expect(model.zoneOf(114), 2);
      expect(model.zoneOf(170), 4);
      expect(model.zoneOf(171), 5);
    });

    test('a bpm below the first zone has no zone', () {
      expect(const HrZoneModel(maxHr: 190).zoneOf(94), isNull);
    });

    test('custom starts move the boundaries', () {
      const model = HrZoneModel(maxHr: 200, startsPct: [55, 65, 75, 85, 95]);

      expect(model.startBpm(1), 110);
      expect(model.endBpm(1), 129);
      expect(model.zoneOf(190), 5);
    });

    test(
      'a live reading below zone 1 reads as zone 1, a missing one as none',
      () {
        const model = HrZoneModel(maxHr: 190);

        expect(model.liveZoneOf(94), 1);
        expect(model.liveZoneOf(114), 2);
        expect(model.liveZoneOf(171), 5);
        expect(model.liveZoneOf(null), isNull);
        expect(model.liveZoneOf(29), isNull);
        expect(model.liveZoneOf(231), isNull);
      },
    );
  });

  group('resolveLocalMaxHr', () {
    test('age 30 gives 187 from the Tanaka estimate', () {
      final max = resolveLocalMaxHr(age: 30);

      expect(max.bpm, 187);
      expect(max.source, MaxHrSource.age);
    });

    test('a manual maximum from 120 to 230 wins over age', () {
      final max = resolveLocalMaxHr(manual: 185, age: 30, strapMax: 200);

      expect(max.bpm, 185);
      expect(max.source, MaxHrSource.manual);
    });

    test('a manual maximum outside 120 to 230 is ignored', () {
      expect(resolveLocalMaxHr(manual: 119, age: 30).source, MaxHrSource.age);
      expect(resolveLocalMaxHr(manual: 231, age: 30).source, MaxHrSource.age);
      expect(resolveLocalMaxHr(manual: 120).bpm, 120);
      expect(resolveLocalMaxHr(manual: 230).bpm, 230);
    });

    test('an age outside 10 to 100 falls through to the strap maximum', () {
      final max = resolveLocalMaxHr(age: 9, strapMax: 201);

      expect(max.bpm, 201);
      expect(max.source, MaxHrSource.strap);
      expect(
        resolveLocalMaxHr(age: 101, strapMax: 201).source,
        MaxHrSource.strap,
      );
    });

    test('a strap maximum outside 140 to 225 is ignored', () {
      expect(resolveLocalMaxHr(strapMax: 139).source, MaxHrSource.fallback);
      expect(resolveLocalMaxHr(strapMax: 226).source, MaxHrSource.fallback);
    });

    test('with nothing else the maximum is 190 labelled a fallback', () {
      final max = resolveLocalMaxHr();

      expect(max.bpm, 190);
      expect(max.source, MaxHrSource.fallback);
    });
  });

  group('validZoneStarts', () {
    test('the default starts are valid', () {
      expect(validZoneStarts(defaultZoneStartsPct), isTrue);
    });

    test('rejects the wrong count, a tie, a low first and a last at 100', () {
      expect(validZoneStarts([50, 60, 70, 80]), isFalse);
      expect(validZoneStarts([50, 60, 60, 80, 90]), isFalse);
      expect(validZoneStarts([29, 60, 70, 80, 90]), isFalse);
      expect(validZoneStarts([50, 60, 70, 80, 100]), isFalse);
      expect(validZoneStarts([50, 60, 70, 80, double.nan]), isFalse);
    });
  });

  group('ageOn', () {
    test('counts whole years up to the birthday', () {
      final birth = DateTime.utc(1992, 6, 15);

      expect(ageOn(birth, today: DateTime.utc(2026, 6, 14)), 33);
      expect(ageOn(birth, today: DateTime.utc(2026, 6, 15)), 34);
    });
  });

  group('validZoneStartsForMax', () {
    test('accepts the usual zones for a max', () {
      expect(validZoneStartsForMax(defaultZoneStartsPct, 190), isTrue);
      expect(validZoneStartsForMax([50, 60, 75, 80, 90], 186), isTrue);
    });

    test('rejects adjacent zone starts less than 2 bpm apart', () {
      // At 120 bpm: 50% starts 60, 51% starts 62, 52% starts 63.
      expect(validZoneStartsForMax([50, 51, 52, 70, 80], 120), isFalse);
    });

    test('rejects non-whole percentages and the shared bad shapes', () {
      expect(validZoneStartsForMax([50.5, 60, 70, 80, 90], 186), isFalse);
      expect(validZoneStartsForMax([50, 60, 60, 80, 90], 186), isFalse);
      expect(validZoneStartsForMax([29, 60, 70, 80, 90], 186), isFalse);
      expect(validZoneStartsForMax([50, 60, 70, 80, 100], 186), isFalse);
    });

    test('knows the usual zones', () {
      expect(isDefaultZoneStarts(defaultZoneStartsPct), isTrue);
      expect(isDefaultZoneStarts([50, 60, 75, 80, 90]), isFalse);
    });
  });

  group('edge rounding', () {
    test('Z2 upper edge 135 stores Z3 start 136 at 73 percent of 186', () {
      final pct = zoneStartPctForUpperEdge(edgeBpm: 135, maxHr: 186);

      expect(pct, 73);
      const starts = [50.0, 60.0, 73.0, 80.0, 90.0];
      expect(
        const HrZoneModel(maxHr: 186, startsPct: starts).startBpm(3),
        136,
      );
      expect(validZoneStartsForMax(starts, 186), isTrue);
    });

    test('the same edge at 185 also round-trips to 136', () {
      final pct = zoneStartPctForUpperEdge(edgeBpm: 135, maxHr: 185);

      expect(pct, 73);
      const starts = [50.0, 60.0, 73.0, 80.0, 90.0];
      expect(
        const HrZoneModel(maxHr: 185, startsPct: starts).startBpm(3),
        136,
      );
    });

    test('a bpm to percentage to bpm round trip keeps the start', () {
      expect(zoneStartPctForBpm(startBpm: 136, maxHr: 186), 73);
      expect(zoneStartBpmForPct(73, 186), 136);
    });

    test('draft bpm edges convert to rising whole percentages', () {
      final pcts = zoneStartsPctForStartsBpm(
        startsBpm: [93, 112, 140, 149, 168],
        maxHr: 186,
      );

      expect(pcts, hasLength(5));
      for (var i = 1; i < pcts.length; i++) {
        expect(pcts[i], greaterThan(pcts[i - 1]));
      }
      expect(
        validZoneStartsForMax(
          [for (final pct in pcts) pct.toDouble()],
          186,
        ),
        isTrue,
      );
    });
  });
}
