import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/wind_down_pattern.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';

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
  test(
    'the settings start off with a 45 minute lead and both buzzes on',
    () async {
      final settings = await WindDownReminderStorage(_MemoryKeyStore()).init();

      expect(settings.enabled.value, isFalse);
      expect(settings.leadMin.value, 45);
      expect(settings.phoneBuzz.value, isTrue);
      expect(settings.strapBuzz.value, isTrue);
      expect(settings.pattern.value, WindDownPattern.double);
    },
  );

  test('every setting survives a restart', () async {
    final store = _MemoryKeyStore();
    final first = await WindDownReminderStorage(store).init();

    await first.setEnabled(true);
    await first.setLeadMin(30);
    await first.setPhoneBuzz(false);
    await first.setStrapBuzz(false);
    await first.setPattern(WindDownPattern.triple);

    final restarted = await WindDownReminderStorage(store).init();
    expect(restarted.enabled.value, isTrue);
    expect(restarted.leadMin.value, 30);
    expect(restarted.phoneBuzz.value, isFalse);
    expect(restarted.strapBuzz.value, isFalse);
    expect(restarted.pattern.value, WindDownPattern.triple);
  });

  test('an unreadable lead and an unknown pattern fall back', () async {
    final store = _MemoryKeyStore()
      ..values[WindDownReminderStorage.leadKey] = 'soon'
      ..values[WindDownReminderStorage.patternKey] = 'morse';

    final settings = await WindDownReminderStorage(store).init();

    expect(settings.leadMin.value, 45);
    expect(settings.pattern.value, WindDownPattern.double);
  });

  test(
    'the stored switch keeps the value the Today chip already reads',
    () async {
      final store = _MemoryKeyStore()
        ..values[WindDownReminderStorage.storageKey] = '1';

      final settings = await WindDownReminderStorage(store).init();

      expect(settings.enabled.value, isTrue);
      await settings.setEnabled(false);
      expect(store.values[WindDownReminderStorage.storageKey], '0');
    },
  );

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
