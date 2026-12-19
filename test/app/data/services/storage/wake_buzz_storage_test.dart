import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/strap_alarm.dart';
import 'package:heliolytics/app/data/services/storage/wake_buzz_storage.dart';

import '../../../../support/memory_settings.dart';

StrapAlarmList _list(List<StrapAlarm> alarms) => StrapAlarmList(
  capabilities: const StrapAlarmCapabilities(
    version: 3,
    maxCount: 10,
    titles: false,
    workday: true,
    smartWake: true,
  ),
  alarms: alarms,
  readAt: DateTime.utc(2026, 12, 4),
);

StrapAlarm _alarm(int index, int hour, {bool on = true}) => StrapAlarm(
  index: index,
  hour: hour,
  minute: 0,
  repeatMask: 0x1F,
  flags: on ? 0x04 : 0x00,
);

void main() {
  test('nothing is chosen at first', () async {
    final settings = WakeBuzzStorage(await openMemorySettings());

    expect(settings.alarmIndex.value, isNull);
  });

  test('the chosen alarm is stored and read back after a restart', () async {
    final store = await openMemorySettings();
    await WakeBuzzStorage(store).setAlarmIndex(3);

    expect(store.getInt(WakeBuzzStorage.alarmIndexKey), 3);
    expect(WakeBuzzStorage(store).alarmIndex.value, 3);
  });

  test('with no choice the first alarm that is on is named', () async {
    final settings = WakeBuzzStorage(await openMemorySettings());
    final list = _list([_alarm(2, 5, on: false), _alarm(0, 7), _alarm(1, 9)]);

    expect(settings.pick(list)!.index, 0);
  });

  test('with none on the first by time is named', () async {
    final settings = WakeBuzzStorage(await openMemorySettings());
    final list = _list([_alarm(2, 5, on: false), _alarm(0, 7, on: false)]);

    expect(settings.pick(list)!.index, 2);
  });

  test('a chosen alarm that is on the strap is the one named', () async {
    final settings = WakeBuzzStorage(await openMemorySettings());
    await settings.setAlarmIndex(1);
    final list = _list([_alarm(0, 7), _alarm(1, 9, on: false)]);

    expect(settings.pick(list)!.index, 1);
  });

  test('a chosen alarm that is gone falls back to the default', () async {
    final settings = WakeBuzzStorage(await openMemorySettings());
    await settings.setAlarmIndex(5);

    expect(settings.pick(_list([_alarm(0, 7)]))!.index, 0);
  });

  test('no list or no alarm names none', () async {
    final settings = WakeBuzzStorage(await openMemorySettings());

    expect(settings.pick(null), isNull);
    expect(settings.pick(_list(const [])), isNull);
  });
}
