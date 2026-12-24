import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_preferences_storage.dart';

import '../../../../support/memory_settings.dart';

void main() {
  test('desired choices stay unset until the user makes one', () async {
    final prefs = StrapHealthPreferencesStorage(testSettings);

    final initial = await prefs.load();
    expect(initial.allDay, isNull);
    expect(initial.lowAlert, isNull);

    await prefs.saveAllDay(true);
    await prefs.saveLowAlert(85);
    final saved = await prefs.load();
    expect(saved.allDay, isTrue);
    expect(saved.lowAlert, 85);
  });

  test('off is retained as an explicit choice', () async {
    final prefs = StrapHealthPreferencesStorage(testSettings);
    await prefs.saveAllDay(false);
    await prefs.saveLowAlert(0);

    final desired = await prefs.load();
    expect(desired.allDay, isFalse);
    expect(desired.lowAlert, 0);
  });

  test('a threshold the strap offered is kept, whatever its value', () async {
    final prefs = StrapHealthPreferencesStorage(testSettings);
    await prefs.saveLowAlert(88);

    expect((await prefs.load()).lowAlert, 88);
  });
}
