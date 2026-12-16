import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/storage/settings_store.dart';

import '../../../../support/memory_settings.dart';

void main() {
  test(
    'a bool, an int and a string are read back as they were stored',
    () async {
      final store = await openMemorySettings();

      await store.set('flag', true);
      await store.set('count', 3);
      await store.set('name', 'HELIO');

      final restarted = await SettingsStore.open();
      expect(restarted.getBool('flag'), isTrue);
      expect(restarted.getInt('count'), 3);
      expect(restarted.getString('name'), 'HELIO');
    },
  );

  test('storing null removes the key', () async {
    final store = await openMemorySettings({'name': 'HELIO'});

    await store.set('name', null);

    expect(store.getString('name'), isNull);
    expect(await SettingsStore.open().then((s) => s.getString('name')), isNull);
  });

  test('a type the store does not keep is refused', () async {
    final store = await openMemorySettings();

    expect(() => store.set('ratio', 0.5), throwsArgumentError);
  });

  test('setRx publishes only after the write lands', () async {
    final platform = RecordingSettingsPlatform();
    final store = await openRecordingSettings(platform);
    final flag = RxBool(false);

    platform.failWrites = true;
    await expectLater(store.setRx(flag, 'flag', true), throwsStateError);
    expect(flag.value, isFalse);

    platform.failWrites = false;
    await store.setRx(flag, 'flag', true);
    expect(flag.value, isTrue);
  });
}
