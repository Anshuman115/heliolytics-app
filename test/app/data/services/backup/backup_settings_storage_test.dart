import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/backup/backup_settings_storage.dart';
import 'package:heliolytics/app/data/services/storage/settings_store.dart';

import '../../../../support/memory_settings.dart';

void main() {
  test(
    'the settings start off with the daily copy off and no folder',
    () async {
      final settings = BackupSettingsStorage(await openMemorySettings());

      expect(settings.daily.value, isFalse);
      expect(settings.folder.value, isNull);
      expect(settings.jobId.value, isNull);
    },
  );

  test('the folder, switch and job survive a restart', () async {
    final first = BackupSettingsStorage(await openMemorySettings());

    await first.setDaily(true);
    await first.setFolder('Documents/Heliolytics');
    await first.setJobId('exp_01');

    final restarted = BackupSettingsStorage(await SettingsStore.open());
    expect(restarted.daily.value, isTrue);
    expect(restarted.folder.value, 'Documents/Heliolytics');
    expect(restarted.jobId.value, 'exp_01');
  });

  test('a blank folder or job clears the choice', () async {
    final settings = BackupSettingsStorage(await openMemorySettings());
    await settings.setFolder('Documents/Heliolytics');
    await settings.setJobId('exp_01');

    await settings.setFolder('  ');
    await settings.setJobId(null);

    final reopened = await SettingsStore.open();
    final restarted = BackupSettingsStorage(reopened);
    expect(restarted.folder.value, isNull);
    expect(restarted.jobId.value, isNull);
    expect(reopened.getString(BackupSettingsStorage.folderKey), isNull);
    expect(reopened.getString(BackupSettingsStorage.jobIdKey), isNull);
  });

  test('a blank stored folder reads as not set', () async {
    final settings = BackupSettingsStorage(
      await openMemorySettings({BackupSettingsStorage.folderKey: '   '}),
    );

    expect(settings.folder.value, isNull);
  });
}
