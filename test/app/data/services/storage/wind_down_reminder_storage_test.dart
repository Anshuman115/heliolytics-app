import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/wind_down_pattern.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';

import '../../../../support/memory_settings.dart';

void main() {
  test(
    'the settings start off with a 45 minute lead and both buzzes on',
    () async {
      final settings = WindDownReminderStorage(await openMemorySettings());

      expect(settings.enabled.value, isFalse);
      expect(settings.leadMin.value, 45);
      expect(settings.phoneBuzz.value, isTrue);
      expect(settings.strapBuzz.value, isTrue);
      expect(settings.pattern.value, WindDownPattern.double);
    },
  );

  test('every setting survives a restart', () async {
    final first = WindDownReminderStorage(await openMemorySettings());

    await first.setEnabled(true);
    await first.setLeadMin(30);
    await first.setPhoneBuzz(false);
    await first.setStrapBuzz(false);
    await first.setPattern(WindDownPattern.triple);

    final restarted = WindDownReminderStorage(await SettingsStore.open());
    expect(restarted.enabled.value, isTrue);
    expect(restarted.leadMin.value, 30);
    expect(restarted.phoneBuzz.value, isFalse);
    expect(restarted.strapBuzz.value, isFalse);
    expect(restarted.pattern.value, WindDownPattern.triple);
  });

  test('a non-positive lead and an unknown pattern fall back', () async {
    final settings = WindDownReminderStorage(
      await openMemorySettings({
        WindDownReminderStorage.leadKey: 0,
        WindDownReminderStorage.patternKey: 'morse',
      }),
    );

    expect(settings.leadMin.value, 45);
    expect(settings.pattern.value, WindDownPattern.double);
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
      'Soft pulse',
      'Double',
      'Triple',
      'Long',
    ]);
    expect(WindDownPattern.double.barMs, [300, 200, 300]);
    expect(WindDownPattern.values.map((pattern) => pattern.wireName), [
      'softPulse',
      'double',
      'triple',
      'long',
    ]);
    expect(WindDownPattern.tryFromWireName('triple'), WindDownPattern.triple);
    expect(WindDownPattern.tryFromWireName('morse'), isNull);
    expect(WindDownPattern.tryFromWireName(null), isNull);
  });
}
