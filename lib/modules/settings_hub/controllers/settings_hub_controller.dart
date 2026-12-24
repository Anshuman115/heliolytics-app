import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/backup_status.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/app/app_version_service.dart';
import 'package:heliolytics/data/services/backup/backup_capabilities_service.dart';
import 'package:heliolytics/data/services/backup/backup_settings_storage.dart';
import 'package:heliolytics/data/services/backup/export_service.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/profile/display_prefs_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';

/// The Settings hub states OpenPencil draws, in priority order.
enum SettingsHubPageState { loading, offline, warning, list }

/// You & settings › Settings hub: the five area rows and the number that
/// need fixing.
///
/// The Preferences row reads the profile and the Data row reads the backup
/// status. The About row's update status (ticket 066) joins [fixCount] through
/// [additionalFixes]. The Help row is static and never counts.
class SettingsHubController extends GetxController {
  SettingsHubController({
    required ProfileService profile,
    required AppVersionService version,
    required ConnectivityState connectivity,
    required ExportService exports,
    required BackupSettingsStorage settings,
    required BackupCapabilitiesService capabilities,
    required DisplayPrefsService display,
    required HrZonesService hrZones,
    int additionalFixes = 0,
    DateTime Function()? now,
  }) : _profileService = profile,
       _version = version,
       _connectivity = connectivity,
       _exports = exports,
       _settings = settings,
       _capabilities = capabilities,
       _display = display,
       _hrZones = hrZones,
       _additionalFixes = additionalFixes,
       _now = now ?? DateTime.now;

  final ProfileService _profileService;
  final AppVersionService _version;
  final ConnectivityState _connectivity;
  final ExportService _exports;
  final BackupSettingsStorage _settings;
  final BackupCapabilitiesService _capabilities;
  final DisplayPrefsService _display;
  final HrZonesService _hrZones;
  final int _additionalFixes;
  final DateTime Function() _now;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<BackupStatus> backup = Rxn<BackupStatus>();
  final Rxn<HrZoneProfile> hrZones = Rxn<HrZoneProfile>();
  int _backupGeneration = 0;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the profile behind the Preferences row and the job behind the Data
  /// row in one pass. A saved copy served after a network failure keeps the
  /// row's labels and marks the page offline.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    final backupRead = _loadBackup();
    final zonesRead = _loadHrZones();
    Object? error;
    try {
      await _profileService.fetchProfile();
    } catch (caught) {
      error = caught;
    }
    await backupRead;
    await zonesRead;
    if (error != null) {
      status.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Settings hub load failed',
        tag: 'settings',
        error: error,
      );
      return;
    }
    status.value = LoadStatus.ready;
  }

  /// Reads the export job the Data row's label counts on. A read that fails
  /// keeps the last known job, marks it not refreshed, and leaves the row
  /// failed without taking the page down. Only the newest read is applied.
  Future<void> _loadBackup() async {
    final generation = ++_backupGeneration;
    final folder = _settings.folder.value;
    final jobId = _settings.jobId.value;
    if (jobId == null || jobId.trim().isEmpty) {
      backup.value = BackupStatus(folder: folder);
      return;
    }
    try {
      final job = await _exports.status(jobId);
      if (generation != _backupGeneration) return;
      backup.value = BackupStatus(job: job, folder: folder);
    } catch (error) {
      if (generation != _backupGeneration) return;
      backup.value = BackupStatus(
        job: backup.value?.job,
        folder: folder,
        stale: true,
      );
      AppLogger.instance.log(
        'Settings hub backup read failed',
        tag: 'settings',
        error: error,
      );
    }
  }

  /// Reads the heart-rate zones profile behind the Heart-rate zones row from
  /// the one provider. A failure leaves the row without a summary.
  Future<void> _loadHrZones() async {
    try {
      hrZones.value = await _hrZones.resolve();
    } catch (error) {
      AppLogger.instance.log(
        'Settings hub heart-rate zones read failed',
        tag: 'settings',
        error: error,
      );
    }
  }

  /// The page state OpenPencil names, in a fixed priority order: the load, then the
  /// saved copy, then the count of failing rows, then the usual list.
  SettingsHubPageState get pageState {
    if (status.value == LoadStatus.loading) {
      return SettingsHubPageState.loading;
    }
    if (offline) return SettingsHubPageState.offline;
    if (fixCount > 0) return SettingsHubPageState.warning;
    return SettingsHubPageState.list;
  }

  /// The phone is showing saved labels after a network failure.
  bool get offline => _connectivity.offline.value;

  /// True when the profile read failed, which is the Preferences row failing.
  bool get preferencesFailed => status.value == LoadStatus.failed;

  /// The rows that need fixing: Preferences, Data, and the rows wired by
  /// later tickets.
  int get fixCount =>
      (preferencesFailed ? 1 : 0) + (dataNeedsFix ? 1 : 0) + _additionalFixes;

  /// The fixes the rows wired by later tickets report.
  int get additionalFixes => _additionalFixes;

  /// True when the Data row needs a fix: no folder, a failed last run, or a
  /// status read that failed. A phone that cannot back up yet has nothing the
  /// owner can fix.
  bool get dataNeedsFix =>
      _capabilities.available && (backup.value?.needsFix ?? false);

  /// The shared backup status the Data row reads, or null before it loads.
  BackupStatus? get backupStatus => backup.value;

  /// True when the last status read failed and the row shows the last known
  /// run, not refreshed.
  bool get dataStale => backup.value?.stale ?? false;

  /// The last run's instant, for the Data row's age.
  DateTime? get backupLastRunAt => backup.value?.lastRun?.at;

  /// The clock the Data row's age is read on, injected so tests are fixed.
  DateTime get now => _now();

  /// The installed version the About row draws, such as `1.0.2`.
  String get version => _version.version.value;

  /// The Preferences row's values, for the view's summary line: the choices
  /// the app applies, so a save on Preferences shows here at once.
  String get units => _display.units.value.wireName;

  String get timeFormat => _display.hour24.value ? '24h' : '12h';

  String get weekStart => _display.weekStart.value.wireName;
}
