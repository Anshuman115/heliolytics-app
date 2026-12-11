import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/backup/backup_settings_storage.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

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
    'the settings start off with the daily copy off and no folder',
    () async {
      final settings = await BackupSettingsStorage(_MemoryKeyStore()).init();

      expect(settings.daily.value, isFalse);
      expect(settings.folder.value, isNull);
      expect(settings.jobId.value, isNull);
    },
  );

  test('the folder, switch and job survive a restart', () async {
    final store = _MemoryKeyStore();
    final first = await BackupSettingsStorage(store).init();

    await first.setDaily(true);
    await first.setFolder('Documents/Heliolytics');
    await first.setJobId('exp_01');

    final restarted = await BackupSettingsStorage(store).init();
    expect(restarted.daily.value, isTrue);
    expect(restarted.folder.value, 'Documents/Heliolytics');
    expect(restarted.jobId.value, 'exp_01');
  });

  test('a blank folder or job clears the choice', () async {
    final store = _MemoryKeyStore();
    final settings = await BackupSettingsStorage(store).init();
    await settings.setFolder('Documents/Heliolytics');
    await settings.setJobId('exp_01');

    await settings.setFolder('  ');
    await settings.setJobId(null);

    final restarted = await BackupSettingsStorage(store).init();
    expect(restarted.folder.value, isNull);
    expect(restarted.jobId.value, isNull);
    expect(store.values.containsKey(BackupSettingsStorage.folderKey), isFalse);
    expect(store.values.containsKey(BackupSettingsStorage.jobIdKey), isFalse);
  });

  test('a blank stored folder reads as not set', () async {
    final store = _MemoryKeyStore()
      ..values[BackupSettingsStorage.folderKey] = '   ';

    final settings = await BackupSettingsStorage(store).init();

    expect(settings.folder.value, isNull);
  });
}
