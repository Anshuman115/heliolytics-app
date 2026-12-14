import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

void main() {
  test(
    'setup remains pending until the selected-range sync completes',
    () async {
      final storage = AuthKeyStorage(store: _MemoryKeyStore());

      expect(await storage.isSetupPending(), isFalse);

      await storage.markSetupPending();
      expect(await storage.isSetupPending(), isTrue);

      await storage.completeSetup();
      expect(await storage.isSetupPending(), isFalse);
    },
  );

  test(
    'forget removes the key, address, name and pending setup only',
    () async {
      final storage = AuthKeyStorage(store: _MemoryKeyStore());
      await storage.save('0102030405060708090a0b0c0d0e0f10');
      await storage.saveMac('aa:bb:cc:dd:a3:f2');
      await storage.saveName('HELIO');
      await storage.markSetupPending();
      await storage.saveBattery(84);
      final syncedAt = DateTime.utc(2026, 12, 14, 6, 30);
      await storage.saveLastFetchAt(syncedAt);

      await storage.forget();

      expect(await storage.read(), isNull);
      expect(await storage.readMac(), isNull);
      expect(await storage.readName(), isNull);
      expect(await storage.isSetupPending(), isFalse);
      expect(await storage.readBattery(), 84);
      expect(await storage.readLastFetchAt(), syncedAt);
    },
  );
}

class _MemoryKeyStore implements AuthKeyStore {
  final _values = <String, String>{};

  @override
  Future<void> delete(String key) async => _values.remove(key);

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;
}
