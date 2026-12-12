import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/wake_buzz_pattern.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/storage/wake_buzz_storage.dart';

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
  test('the alarm starts off, at 06:30, following the plan', () async {
    final settings = await WakeBuzzStorage(_MemoryKeyStore()).init();

    expect(settings.enabled.value, isFalse);
    expect(settings.time.value, '06:30');
    expect(settings.daysMask.value, '0000000');
    expect(settings.pattern.value, WakeBuzzPattern.rise);
    expect(settings.followPlan.value, isTrue);
  });

  test('every setting survives a restart', () async {
    final store = _MemoryKeyStore();
    final first = await WakeBuzzStorage(store).init();

    await first.setEnabled(true);
    await first.setTime('07:15');
    await first.setDaysMask('1111100');
    await first.setFollowPlan(false);

    final restarted = await WakeBuzzStorage(store).init();
    expect(restarted.enabled.value, isTrue);
    expect(restarted.time.value, '07:15');
    expect(restarted.daysMask.value, '1111100');
    expect(restarted.pattern.value, WakeBuzzPattern.rise);
    expect(restarted.followPlan.value, isFalse);
  });

  test('an unreadable time, days mask and pattern fall back', () async {
    final store = _MemoryKeyStore()
      ..values[WakeBuzzStorage.timeKey] = '6:5'
      ..values[WakeBuzzStorage.daysMaskKey] = '1111'
      ..values[WakeBuzzStorage.patternKey] = 'morse';

    final settings = await WakeBuzzStorage(store).init();

    expect(settings.time.value, '06:30');
    expect(settings.daysMask.value, '0000000');
    expect(settings.pattern.value, WakeBuzzPattern.rise);
  });

  test('a time outside the clock falls back', () async {
    final store = _MemoryKeyStore()..values[WakeBuzzStorage.timeKey] = '25:10';

    final settings = await WakeBuzzStorage(store).init();

    expect(settings.time.value, '06:30');
  });

  test('the switch keeps the stored on and off values', () async {
    final store = _MemoryKeyStore();
    final settings = await WakeBuzzStorage(store).init();

    await settings.setEnabled(true);
    expect(store.values[WakeBuzzStorage.storageKey], '1');
    await settings.setEnabled(false);
    expect(store.values[WakeBuzzStorage.storageKey], '0');
  });

  test('the Rise pattern carries the name and bars the row draws', () {
    expect(WakeBuzzPattern.values.map((pattern) => pattern.label), ['Rise']);
    expect(WakeBuzzPattern.rise.barMs, [300, 200, 300, 200, 600]);
    expect(WakeBuzzPattern.rise.wireName, 'rise');
    expect(WakeBuzzPattern.tryFromWireName('rise'), WakeBuzzPattern.rise);
    expect(WakeBuzzPattern.tryFromWireName('morse'), isNull);
    expect(WakeBuzzPattern.tryFromWireName(null), isNull);
  });
}
