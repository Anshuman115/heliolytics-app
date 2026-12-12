import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/storage/update_check_storage.dart';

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
  test('starts with the daily check on and no last check', () async {
    final settings = await UpdateCheckStorage(_MemoryKeyStore()).init();

    expect(settings.daily.value, isTrue);
    expect(settings.lastCheckedAt.value, isNull);
    expect(settings.lastResult.value, isNull);
  });

  test('the switch and the last check survive a restart', () async {
    final store = _MemoryKeyStore();
    final first = await UpdateCheckStorage(store).init();

    await first.setDaily(false);
    await first.recordCheck(
      UpdateCheckResult.available,
      at: DateTime.utc(2026, 12, 12, 7, 30),
    );

    final restarted = await UpdateCheckStorage(store).init();
    expect(restarted.daily.value, isFalse);
    expect(restarted.lastCheckedAt.value, DateTime.utc(2026, 12, 12, 7, 30));
    expect(restarted.lastResult.value, UpdateCheckResult.available);
  });

  test('an unknown stored result reads as null', () async {
    final store = _MemoryKeyStore()
      ..values[UpdateCheckStorage.lastResultKey] = 'maybe-later';

    final settings = await UpdateCheckStorage(store).init();

    expect(settings.lastResult.value, isNull);
  });

  test('the result is stored by name', () async {
    final store = _MemoryKeyStore();
    final settings = await UpdateCheckStorage(store).init();

    await settings.recordCheck(UpdateCheckResult.failed);

    expect(store.values[UpdateCheckStorage.lastResultKey], 'failed');
    expect(settings.lastResult.value, UpdateCheckResult.failed);
  });

  test('an unreadable instant reads as no check', () async {
    final store = _MemoryKeyStore()
      ..values[UpdateCheckStorage.lastCheckedKey] = 'soon';

    final settings = await UpdateCheckStorage(store).init();

    expect(settings.lastCheckedAt.value, isNull);
  });

  test('a local instant is kept as UTC', () async {
    final store = _MemoryKeyStore();
    final settings = await UpdateCheckStorage(store).init();

    await settings.recordCheck(
      UpdateCheckResult.offline,
      at: DateTime(2026, 12, 12, 7, 30),
    );

    expect(settings.lastCheckedAt.value!.isUtc, isTrue);
    expect(
      DateTime.parse(store.values[UpdateCheckStorage.lastCheckedKey]!).isUtc,
      isTrue,
    );
  });
}
