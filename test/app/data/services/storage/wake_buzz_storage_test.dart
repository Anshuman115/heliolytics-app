import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/wake_buzz_pattern.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';
import 'package:heliolytics/app/data/services/storage/wake_buzz_storage.dart';

import '../../../../support/memory_settings.dart';

void main() {
  test('the alarm starts off, at 06:30, following the plan', () async {
    final settings = WakeBuzzStorage(await openMemorySettings());

    expect(settings.enabled.value, isFalse);
    expect(settings.time.value, '06:30');
    expect(settings.daysMask.value, '0000000');
    expect(settings.pattern.value, WakeBuzzPattern.rise);
    expect(settings.followPlan.value, isTrue);
  });

  test('every setting survives a restart', () async {
    final first = WakeBuzzStorage(await openMemorySettings());

    await first.setEnabled(true);
    await first.setTime('07:15');
    await first.setDaysMask('1111100');
    await first.setFollowPlan(false);

    final restarted = WakeBuzzStorage(await SettingsStore.open());
    expect(restarted.enabled.value, isTrue);
    expect(restarted.time.value, '07:15');
    expect(restarted.daysMask.value, '1111100');
    expect(restarted.pattern.value, WakeBuzzPattern.rise);
    expect(restarted.followPlan.value, isFalse);
  });

  test('an unreadable time, days mask and pattern fall back', () async {
    final settings = WakeBuzzStorage(
      await openMemorySettings({
        WakeBuzzStorage.timeKey: '6:5',
        WakeBuzzStorage.daysMaskKey: '1111',
        WakeBuzzStorage.patternKey: 'morse',
      }),
    );

    expect(settings.time.value, '06:30');
    expect(settings.daysMask.value, '0000000');
    expect(settings.pattern.value, WakeBuzzPattern.rise);
  });

  test('a time outside the clock falls back', () async {
    final settings = WakeBuzzStorage(
      await openMemorySettings({WakeBuzzStorage.timeKey: '25:10'}),
    );

    expect(settings.time.value, '06:30');
  });

  test('the switch is stored as a boolean', () async {
    final store = await openMemorySettings();
    final settings = WakeBuzzStorage(store);

    await settings.setEnabled(true);
    expect(store.getBool(WakeBuzzStorage.storageKey), isTrue);
    await settings.setEnabled(false);
    expect(store.getBool(WakeBuzzStorage.storageKey), isFalse);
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
