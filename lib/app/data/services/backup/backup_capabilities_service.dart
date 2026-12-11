import 'package:heliolytics/app/data/models/backup_folder.dart';
import 'package:heliolytics/app/data/models/backup_save_status.dart';
import 'package:heliolytics/app/data/models/backup_schedule_status.dart';
import 'package:heliolytics/app/data/models/backup_zip.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The phone capabilities the Backup screen needs before they exist on this
/// phone: the folder picker, the daily charging schedule, the zip handover for
/// a restore, and saving a copy through the share sheet.
///
/// Each method reads its bundled capability fixture until the real capability
/// lands. The values are shaped exactly like the results the real APIs return.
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

  /// The folder the phone's picker returns.
  Future<BackupFolder> pickFolder() async {
    final data = await capabilityFixture(folderCapability);
    return parseModel(folderCapability, () => BackupFolder.fromJson(data));
  }

  /// Registers or clears the daily copy that runs while the phone charges.
  Future<BackupScheduleStatus> scheduleDaily({required bool enabled}) async {
    final data = await capabilityFixture(scheduleCapability);
    return parseModel(
      scheduleCapability,
      () => BackupScheduleStatus.fromJson(data),
    );
  }

  /// The zip the owner picks from the phone for a restore.
  Future<BackupZip> pickRestoreFile() async {
    final data = await capabilityFixture(zipCapability);
    return parseModel(zipCapability, () => BackupZip.fromJson(data));
  }

  /// The zip behind a copy in the job's history, downloaded for a restore.
  Future<BackupZip> downloadCopy() async {
    final data = await capabilityFixture(zipCapability);
    return parseModel(zipCapability, () => BackupZip.fromJson(data));
  }

  /// Saves the newest copy through the share sheet.
  Future<BackupSaveStatus> saveCopy() async {
    final data = await capabilityFixture(saveCapability);
    return parseModel(saveCapability, () => BackupSaveStatus.fromJson(data));
  }
}
