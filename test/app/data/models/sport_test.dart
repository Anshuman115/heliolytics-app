import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/sport.dart';

void main() {
  group('sportCatalog', () {
    test('holds the 45 sports', () {
      expect(sportCatalog, hasLength(45));
    });

    test('family counts are 10, 12, 8, 4, 9 and 2', () {
      expect(sportsIn(SportFamily.distance), hasLength(10));
      expect(sportsIn(SportFamily.indoorCardio), hasLength(12));
      expect(sportsIn(SportFamily.strengthIntervals), hasLength(8));
      expect(sportsIn(SportFamily.mindBody), hasLength(4));
      expect(sportsIn(SportFamily.games), hasLength(9));
      expect(sportsIn(SportFamily.other), hasLength(2));
    });

    test('ids are unique', () {
      final ids = sportCatalog.map((sport) => sport.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
    });

    test('every strap type is unique', () {
      final types = sportCatalog
          .map((sport) => sport.strapType)
          .whereType<int>()
          .toList();
      expect(types.toSet(), hasLength(types.length));
    });

    test('exactly the 9 Distance sports other than Swim record a route', () {
      final withGps = sportCatalog.where((sport) => sport.gps).toList();
      expect(withGps, hasLength(9));
      for (final sport in withGps) {
        expect(sport.family, SportFamily.distance);
        expect(sport.id, isNot('open_water_swim'));
      }
      expect(sportById('open_water_swim')?.gps, isFalse);
    });
  });

  group('searchSports', () {
    test('puts Climbing first, then the other cl names in catalog order', () {
      expect(searchSports('cl').map((sport) => sport.name), [
        'Climbing',
        'Outdoor cycling',
        'Indoor cycling',
        'Rock climbing',
      ]);
    });

    test('trims the text and ignores case', () {
      expect(searchSports('  RUN ').map((sport) => sport.name), [
        'Run',
        'Trail run',
      ]);
    });

    test('empty text finds nothing', () {
      expect(searchSports('   '), isEmpty);
    });
  });

  test('sportForStrapType maps 1 to Run', () {
    expect(sportForStrapType(1)?.id, 'run');
    expect(sportForStrapType(9999), isNull);
  });
}
