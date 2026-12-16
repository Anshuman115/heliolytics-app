import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// The Backup settings kept on the phone: whether the daily copy runs, the
/// folder the owner chose, and the job the phone watches for status.
///
/// It starts off with the daily copy off, no folder and no job; the Backup
/// screen edits it and the folder picker writes the path it got back from the
/// phone.
class BackupSettingsStorage extends GetxService {
  BackupSettingsStorage(this._store)
    : _daily = RxBool(_store.getBool(dailyKey) ?? false),
      _folder = Rxn<String>(_clean(_store.getString(folderKey))),
      _jobId = Rxn<String>(_clean(_store.getString(jobIdKey)));

  final SettingsStore _store;

  static const String dailyKey = 'backup_daily';
  static const String folderKey = 'backup_folder';
  static const String jobIdKey = 'backup_job_id';

  final RxBool _daily;
  final Rxn<String> _folder;
  final Rxn<String> _jobId;

  /// The daily copy switch as stored.
  RxBool get daily => _daily;

  /// The folder path this phone returned, such as `Documents/Heliolytics`;
  /// null until the owner picks one.
  Rxn<String> get folder => _folder;

  /// The job the phone reads its status from; null before the first backup.
  Rxn<String> get jobId => _jobId;

  /// Stores the switch and updates the value the screen draws.
  Future<void> setDaily(bool value) => _store.setRx(_daily, dailyKey, value);

  /// Stores the folder path the picker returned. A null or blank path clears
  /// the choice.
  Future<void> setFolder(String? path) async {
    final clean = _clean(path);
    await _store.set(folderKey, clean);
    _folder.value = clean;
  }

  /// Stores the job the screen reads its status from; a null or blank id
  /// clears it.
  Future<void> setJobId(String? id) async {
    final clean = _clean(id);
    await _store.set(jobIdKey, clean);
    _jobId.value = clean;
  }

  /// [value] trimmed; blank is treated as not set.
  static String? _clean(String? value) {
    final clean = value?.trim();
    return clean == null || clean.isEmpty ? null : clean;
  }
}
