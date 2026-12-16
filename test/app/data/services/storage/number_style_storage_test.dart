import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/number_style.dart';
import 'package:heliolytics/app/data/services/storage/number_style_storage.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

import '../../../../support/memory_settings.dart';

void main() {
  test('the style starts on plain digits', () async {
    final storage = NumberStyleStorage(await openMemorySettings());

    expect(storage.style.value, NumberStyle.plain);
  });

  test('the picked style survives a restart', () async {
    final settings = await openMemorySettings();
    await NumberStyleStorage(settings).setStyle(NumberStyle.dots);

    final restarted = NumberStyleStorage(await SettingsStore.open());

    expect(restarted.style.value, NumberStyle.dots);
    expect(settings.getString(NumberStyleStorage.storageKey), 'dots');
  });

  test('an unknown stored style falls back to plain digits', () async {
    final storage = NumberStyleStorage(
      await openMemorySettings({NumberStyleStorage.storageKey: 'roman'}),
    );

    expect(storage.style.value, NumberStyle.plain);
  });

  test('the two styles carry the names the chips store', () {
    expect(NumberStyle.values.map((style) => style.wireName), [
      'plain',
      'dots',
    ]);
    expect(NumberStyle.fromWire('dots'), NumberStyle.dots);
    expect(NumberStyle.fromWire(null), isNull);
  });
}
