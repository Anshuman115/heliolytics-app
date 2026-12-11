import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/workouts/sport_history_storage.dart';

ActivityMetric _workout({
  required DateTime startedAt,
  String? sportId,
  int sportType = 1,
  String sportName = '',
  double? distanceM,
  int? sets,
}) => ActivityMetric(
  kind: ActivityKind.workout,
  dayKey: '2026-12-11',
  startedAt: startedAt,
  endedAt: startedAt.add(const Duration(minutes: 40)),
  durationSec: 2400,
  sportType: sportType,
  sportName: sportName,
  hasDetail: true,
  sportId: sportId,
  distanceM: distanceM,
  sets: sets,
);

void main() {
  test('rows round-trip through storage', () async {
    final store = _MemoryStore({});
    final storage = SportHistoryStorage(store);
    final rows = [
      _workout(
        startedAt: DateTime.utc(2026, 12, 10, 4, 30),
        sportId: 'run',
        sportName: 'Tue intervals',
        distanceM: 6900,
      ),
      _workout(
        startedAt: DateTime.utc(2026, 12, 9, 5, 0),
        sportType: 52,
        sets: 4,
      ),
    ];

    await storage.save(rows);
    final loaded = await storage.read();

    expect(loaded, hasLength(2));
    expect(loaded!.first.sportId, 'run');
    expect(loaded.first.sportName, 'Tue intervals');
    expect(loaded.first.distanceM, 6900);
    expect(loaded.first.startedAt, DateTime.utc(2026, 12, 10, 4, 30));
    expect(loaded.last.sportId, isNull);
    expect(loaded.last.sportType, 52);
    expect(loaded.last.sets, 4);
  });

  test('an absent copy reads as null', () async {
    final storage = SportHistoryStorage(_MemoryStore({}));

    expect(await storage.read(), isNull);
  });

  test('an unreadable copy reads as null', () async {
    final storage = SportHistoryStorage(
      _MemoryStore({sportHistoryStorageKey: 'not json'}),
    );

    expect(await storage.read(), isNull);
  });
}

class _MemoryStore implements AuthKeyStore {
  _MemoryStore(this.values);

  final Map<String, String> values;

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}
