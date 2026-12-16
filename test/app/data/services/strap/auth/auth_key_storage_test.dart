import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';

import '../../../../../support/memory_settings.dart';
import '../../../../../support/memory_store.dart';

void main() {
  test(
    'setup remains pending until the selected-range sync completes',
    () async {
      final storage = AuthKeyStorage(
        store: MemoryStore(),
        settings: testSettings,
      );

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
      final storage = AuthKeyStorage(
        store: MemoryStore(),
        settings: testSettings,
      );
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

  test(
    'the key and address stay secret; the rest is kept as a setting',
    () async {
      final secrets = MemoryStore();
      final storage = AuthKeyStorage(store: secrets, settings: testSettings);

      await storage.save('0102030405060708090a0b0c0d0e0f10');
      await storage.saveMac('aa:bb:cc:dd:a3:f2');
      await storage.saveName('HELIO');
      await storage.markSetupPending();
      await storage.saveBattery(84);
      await storage.saveLastFetchAt(DateTime.utc(2026, 12, 14, 6, 30));

      expect(secrets.data.keys, {authKeyStorageKey, strapMacStorageKey});
      expect(testSettings.getString(strapNameStorageKey), 'HELIO');
      expect(testSettings.getBool(strapSetupPendingStorageKey), isTrue);
      expect(testSettings.getInt(strapBatteryStorageKey), 84);
      expect(
        testSettings.getString(strapLastFetchStorageKey),
        '2026-12-14T06:30:00.000Z',
      );
    },
  );
}
