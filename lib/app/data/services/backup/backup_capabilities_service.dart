import 'package:heliolytics/app/data/models/backup_folder.dart';
import 'package:heliolytics/app/data/models/backup_save_status.dart';
import 'package:heliolytics/app/data/models/backup_schedule_status.dart';
import 'package:heliolytics/app/data/models/backup_zip.dart';
import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';

/// The phone capabilities the Backup screen needs before they exist on this
/// phone: the folder picker, the daily charging schedule, the zip handover for
/// a restore, and saving a copy through the share sheet.
///
/// Only a demo build answers these with the bundled capability samples: in
/// demo nothing leaves the phone, so a sample is safe. In every other build,
/// including debug, each call throws [CapabilityUnavailable] so a sample can
/// never stand in for a real pick, schedule, download or share.
class BackupCapabilitiesService extends ApiService {
  BackupCapabilitiesService(
    super.config, {
    super.dio,
    super.policy,
    super.signer,
  });

  static const String folderCapability = 'backup-folder';
  static const String scheduleCapability = 'backup-schedule';
  static const String zipCapability = 'backup-zip';
  static const String saveCapability = 'backup-save';

  /// True when the capability samples may answer, which is demo only.
  ///
  /// The real folder picker, charging schedule, zip handover and share sheet
  /// (packages `file_picker`, `workmanager`, `share_plus`, `path_provider`)
  /// are owed before `main`.
  bool get available => demo;

  /// The folder the phone's picker returns.
  Future<BackupFolder> pickFolder() async {
    final data = await _capability(folderCapability);
    return parseModel(folderCapability, () => BackupFolder.fromJson(data));
  }

  /// Registers or clears the daily copy that runs while the phone charges.
  Future<BackupScheduleStatus> scheduleDaily({required bool enabled}) async {
    final data = await _capability(scheduleCapability);
    return parseModel(
      scheduleCapability,
      () => BackupScheduleStatus.fromJson(data),
    );
  }

  /// The zip the owner picks from the phone for a restore.
  Future<BackupZip> pickRestoreFile() async {
    final data = await _capability(zipCapability);
    return parseModel(zipCapability, () => BackupZip.fromJson(data));
  }

  /// The zip behind [copy], the history row the owner chose, downloaded for a
  /// restore.
  ///
  /// The server contract has no per-copy download URL, so outside demo no
  /// copy can be fetched; this throws [CapabilityUnavailable] instead.
  Future<BackupZip> downloadCopy({ExportRun? copy}) async {
    final data = await _capability(zipCapability);
    return parseModel(zipCapability, () => BackupZip.fromJson(data));
  }

  /// Saves [zip], the newest copy, through the share sheet.
  Future<BackupSaveStatus> saveCopy({BackupZip? zip}) async {
    final data = await _capability(saveCapability);
    return parseModel(saveCapability, () => BackupSaveStatus.fromJson(data));
  }

  Future<Map<String, dynamic>> _capability(String name) async {
    if (!available) throw CapabilityUnavailable(name);
    return capabilityFixture(name);
  }
}
