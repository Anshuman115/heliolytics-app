import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

/// The Backup settings kept on the phone: whether the daily copy runs, the
/// folder the owner chose, and the job the phone watches for status.
///
/// It starts off with the daily copy off, no folder and no job; the Backup
/// screen edits it and the folder picker writes the path it got back from the
/// phone.
class BackupSettingsStorage extends GetxService {
  BackupSettingsStorage(this._store);

  final AuthKeyStore _store;

  static const String dailyKey = 'backup_daily';
  static const String folderKey = 'backup_folder';
  static const String jobIdKey = 'backup_job_id';

  final RxBool _daily = false.obs;
  final Rxn<String> _folder = Rxn<String>();
  final Rxn<String> _jobId = Rxn<String>();

  /// The daily copy switch as stored.
  RxBool get daily => _daily;

  /// The folder path this phone returned, such as `Documents/Heliolytics`;
  /// null until the owner picks one.
  Rxn<String> get folder => _folder;

  /// The job the phone reads its status from; null before the first backup.
  Rxn<String> get jobId => _jobId;

  /// Reads the stored settings once at startup.
  Future<BackupSettingsStorage> init() async {
    _daily.value = await readDaily();
    _folder.value = await readFolder();
    _jobId.value = await readJobId();
    return this;
  }

  /// The stored switch; only the on value counts as on.
  Future<bool> readDaily() async => await _store.read(dailyKey) == '1';

  /// Stores the switch and updates the value the screen draws.
  Future<void> setDaily(bool value) async {
    await _store.write(dailyKey, value ? '1' : '0');
    _daily.value = value;
  }

  /// The stored folder; blank is treated as not set.
  Future<String?> readFolder() async {
    final stored = await _store.read(folderKey);
    if (stored == null || stored.trim().isEmpty) return null;
    return stored.trim();
  }

  /// Stores the folder path the picker returned. A null or blank path clears
  /// the choice.
  Future<void> setFolder(String? path) async {
    final clean = path?.trim();
    if (clean == null || clean.isEmpty) {
      await _store.delete(folderKey);
      _folder.value = null;
      return;
    }
    await _store.write(folderKey, clean);
    _folder.value = clean;
  }

  /// The stored job id; blank is treated as not set.
  Future<String?> readJobId() async {
    final stored = await _store.read(jobIdKey);
    if (stored == null || stored.trim().isEmpty) return null;
    return stored.trim();
  }

  /// Stores the job the screen reads its status from.
  Future<void> setJobId(String? id) async {
    final clean = id?.trim();
    if (clean == null || clean.isEmpty) {
      await _store.delete(jobIdKey);
      _jobId.value = null;
      return;
    }
    await _store.write(jobIdKey, clean);
    _jobId.value = clean;
  }
}
