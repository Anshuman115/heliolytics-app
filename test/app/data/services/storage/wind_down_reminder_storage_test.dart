import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/wind_down_pattern.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';

import '../../../../support/memory_settings.dart';

void main() {
  test('the settings start off with both buzzes on', () async {
    final settings = WindDownReminderStorage(await openMemorySettings());

    expect(settings.enabled.value, isFalse);
    expect(settings.phoneBuzz.value, isTrue);
    expect(settings.strapBuzz.value, isTrue);
    expect(settings.pattern.value, WindDownPattern.twoShort);
  });

  test('every setting survives a restart', () async {
    final first = WindDownReminderStorage(await openMemorySettings());

    await first.setEnabled(true);
    await first.setPhoneBuzz(false);
    await first.setStrapBuzz(false);
    await first.setPattern(WindDownPattern.oneLong);

    final restarted = WindDownReminderStorage(await SettingsStore.open());
    expect(restarted.enabled.value, isTrue);
    expect(restarted.phoneBuzz.value, isFalse);
    expect(restarted.strapBuzz.value, isFalse);
    expect(restarted.pattern.value, WindDownPattern.oneLong);
  });

  test('an unknown pattern falls back', () async {
    final settings = WindDownReminderStorage(
      await openMemorySettings({WindDownReminderStorage.patternKey: 'morse'}),
    );

    expect(settings.pattern.value, WindDownPattern.twoShort);
  });

  test('the switch is stored as a boolean the Today chip reads', () async {
    final store = await openMemorySettings({
      WindDownReminderStorage.storageKey: true,
    });
    final settings = WindDownReminderStorage(store);

    expect(settings.enabled.value, isTrue);
    await settings.setEnabled(false);
    expect(store.getBool(WindDownReminderStorage.storageKey), isFalse);
  });

  test('the four patterns carry the names and bars the sheet draws', () {
    expect(WindDownPattern.values.map((pattern) => pattern.label), [
      'One short',
      'Two short',
      'Three short',
      'One long',
    ]);
    expect(WindDownPattern.twoShort.barMs, [150, 150, 150]);
    expect(WindDownPattern.values.map((pattern) => pattern.wireName), [
      'oneShort',
      'twoShort',
      'threeShort',
      'oneLong',
    ]);
    expect(
      WindDownPattern.tryFromWireName('threeShort'),
      WindDownPattern.threeShort,
    );
    expect(WindDownPattern.tryFromWireName('morse'), isNull);
    expect(WindDownPattern.tryFromWireName(null), isNull);
  });

  test(
    'the strap alarm the reminder wrote is remembered across a restart',
    () async {
      final store = await openMemorySettings();
      final settings = WindDownReminderStorage(store);
      expect(settings.strapAlarm.value, isNull);

      await settings.setStrapAlarm(
        const WindDownStrapAlarm(
          index: 4,
          hour: 22,
          minute: 0,
          repeatMask: 0x4F,
        ),
      );

      final back = WindDownReminderStorage(store).strapAlarm.value!;
      expect(back.index, 4);
      expect(back.sameSchedule(22, 0, 0x4F), isTrue);
      expect(back.sameSchedule(22, 5, 0x4F), isFalse);
      expect(back.sameSchedule(22, 0, 0x1F), isFalse);

      await settings.setStrapAlarm(null);
      expect(store.getString(WindDownReminderStorage.strapAlarmKey), isNull);
      expect(WindDownReminderStorage(store).strapAlarm.value, isNull);
    },
  );

  test('an unreadable strap alarm record is none', () async {
    for (final text in ['', '1,2,3', '1,2,3,x', '1,2,3,4,5']) {
      final settings = WindDownReminderStorage(
        await openMemorySettings({WindDownReminderStorage.strapAlarmKey: text}),
      );
      expect(settings.strapAlarm.value, isNull, reason: text);
    }
  });
}
