import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/number_style.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/storage/number_style_storage.dart';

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
  test('the style starts on plain digits', () async {
    final storage = await NumberStyleStorage(_MemoryKeyStore()).init();

    expect(storage.style.value, NumberStyle.plain);
  });

  test('the picked style survives a restart', () async {
    final store = _MemoryKeyStore();
    final first = await NumberStyleStorage(store).init();

    await first.setStyle(NumberStyle.dots);

    final restarted = await NumberStyleStorage(store).init();
    expect(restarted.style.value, NumberStyle.dots);
    expect(store.values[NumberStyleStorage.storageKey], 'dots');
  });

  test('an unknown stored style falls back to plain digits', () async {
    final store = _MemoryKeyStore()
      ..values[NumberStyleStorage.storageKey] = 'roman';

    final storage = await NumberStyleStorage(store).init();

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
