import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/backup_folder.dart';
import 'package:heliolytics/app/data/models/backup_save_status.dart';
import 'package:heliolytics/app/data/models/backup_schedule_status.dart';
import 'package:heliolytics/app/data/models/backup_zip.dart';
import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/data/models/import_result.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/backup/backup_capabilities_service.dart';
import 'package:heliolytics/app/data/services/backup/backup_settings_storage.dart';
import 'package:heliolytics/app/data/services/backup/export_service.dart';
import 'package:heliolytics/app/data/services/backup/import_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/modules/backup/controllers/backup_controller.dart';

class MockExportService extends Mock implements ExportService {}

class MockImportService extends Mock implements ImportService {}

class MockBackupCapabilities extends Mock
    implements BackupCapabilitiesService {}

/// Keeps the stored backup settings and records every write, so a test can
/// see that the switch or the folder landed before the next step.
class RecordingKeyStore implements AuthKeyStore {
  final Map<String, String> values = {};
  final List<String> log = [];
  bool failWrites = false;
  final Set<String> failKeys = {};

  @override
  Future<void> write(String key, String value) async {
    if (failWrites || failKeys.contains(key)) {
      throw StateError('store unavailable');
    }
    values[key] = value;
    log.add('write:$key');
  }

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> delete(String key) async {
    if (failWrites) throw StateError('store unavailable');
    values.remove(key);
    log.add('delete:$key');
  }
}

BackupZip backupZip({String? dayKey = '2026-12-04'}) => BackupZip(
  fileName: 'hl-${dayKey ?? '2026-12-04'}.zip',
  dayKey: dayKey,
  sizeBytes: 14000000,
  zipBase64: 'UEsFBgAAAAAAAAAAAAAAAAAAAAAAAA==',
);

ExportRun run({
  String dayKey = '2026-12-05',
  bool ok = true,
  String? errorCode,
}) => ExportRun(
  at: DateTime.utc(2026, 12, int.parse(dayKey.substring(8, 10)), 3),
  ok: ok,
  errorCode: errorCode,
  records: 120000,
  settings: 12,
  sizeBytes: 14200000,
  tableCount: 31,
);

ExportJob backupJob({
  String id = 'exp_01',
  ExportState? state = ExportState.ready,
  bool? lastOk = true,
  String? lastErrorCode,
  String? error,
  int percent = 100,
  List<ExportRun>? runs,
}) => ExportJob(
  jobId: id,
  state: state,
  percent: percent,
  url: 'https://example.invalid/export-$id.zip',
  error: error,
  sizeBytes: 14200000,
  tableCount: 31,
  tables: const ['heart_rate', 'sleep_session', 'stress'],
  runs30:
      runs ??
      (lastOk == null ? const [] : [run(ok: lastOk, errorCode: lastErrorCode)]),
);

/// Stubs every capability the screen can reach, and a successful upload.
void stubBackupServices({
  required MockExportService exports,
  required MockImportService imports,
  required MockBackupCapabilities capabilities,
  ImportResult? uploadResult,
}) {
  when(
    () => capabilities.pickFolder(),
  ).thenAnswer((_) async => const BackupFolder(path: 'Documents/Heliolytics'));
  when(
    () => capabilities.scheduleDaily(enabled: any(named: 'enabled')),
  ).thenAnswer((_) async => const BackupScheduleStatus(scheduled: true));
  registerFallbackValue(backupZip());
  registerFallbackValue(run());
  when(
    () => capabilities.pickRestoreFile(),
  ).thenAnswer((_) async => backupZip());
  when(
    () => capabilities.downloadCopy(copy: any(named: 'copy')),
  ).thenAnswer((_) async => backupZip());
  when(
    () => capabilities.saveCopy(zip: any(named: 'zip')),
  ).thenAnswer((_) async => const BackupSaveStatus(saved: true));
  when(() => imports.uploadZip(any())).thenAnswer(
    (_) async =>
        uploadResult ??
        const ImportResult(records: 4120, settings: 12, skipped: 0),
  );
}

/// A controller over the mocks, with a clock the test controls.
BackupController backupController({
  required MockExportService exports,
  required MockImportService imports,
  required BackupSettingsStorage settings,
  required MockBackupCapabilities capabilities,
  required ConnectivityState connectivity,
  DateTime Function()? now,
}) => BackupController(
  exports: exports,
  imports: imports,
  settings: settings,
  capabilities: capabilities,
  connectivity: connectivity,
  now: now ?? () => DateTime.utc(2026, 12, 5, 15),
);
