import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/storage/badge_seen_storage.dart';

class _MemoryKeyStore implements AuthKeyStore {
  final values = <String, String>{};

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  test('reads null before anything was saved', () async {
    final storage = await BadgeSeenStorage(_MemoryKeyStore()).init();

    expect(await storage.read(), isNull);
  });

  test('saves a UTC instant that survives a restart', () async {
    final store = _MemoryKeyStore();
    final first = await BadgeSeenStorage(store).init();

    await first.save(DateTime.utc(2026, 12, 12, 7, 10));

    expect(
      store.values[BadgeSeenStorage.storageKey],
      '2026-12-12T07:10:00.000Z',
    );
    final restarted = await BadgeSeenStorage(store).init();
    expect(await restarted.read(), DateTime.utc(2026, 12, 12, 7, 10));
  });

  test('a local instant is saved as UTC', () async {
    final store = _MemoryKeyStore();
    final storage = await BadgeSeenStorage(store).init();
    final local = DateTime.utc(2026, 12, 12, 7, 10).toLocal();

    await storage.save(local);

    expect(await storage.read(), DateTime.utc(2026, 12, 12, 7, 10));
  });

  test('an unparseable value reads as null and is dropped', () async {
    final store = _MemoryKeyStore()
      ..values[BadgeSeenStorage.storageKey] = 'yesterday';

    final storage = await BadgeSeenStorage(store).init();

    expect(await storage.read(), isNull);
    expect(store.values, isEmpty);
  });
}
