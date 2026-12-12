import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/backup_zip.dart';
import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/backup/backup_capabilities_service.dart';
import 'package:heliolytics/app/data/services/backup/export_service.dart';
import 'package:heliolytics/app/modules/data_export/controllers/data_export_controller.dart';

class MockExportService extends Mock implements ExportService {}

class MockBackupCapabilities extends Mock
    implements BackupCapabilitiesService {}

/// A controller over the mocks, with a clock the test controls. The default
/// instant is 2026-12-05 in IST, so IST today is 2026-12-05.
DataExportController dataExportController({
  required MockExportService exports,
  required MockBackupCapabilities capabilities,
  required dynamic connectivity,
  DateTime Function()? now,
}) => DataExportController(
  exports: exports,
  capabilities: capabilities,
  connectivity: connectivity,
  now: now ?? () => DateTime.utc(2026, 12, 5, 9, 30),
);

/// One job the way the server reports it.
ExportJob exportJob({
  String id = 'exp_09',
  ExportState? state = ExportState.running,
  int percent = 62,
  int? sizeBytes = 6200000,
  int tableCount = 5,
  String? error,
}) => ExportJob(
  jobId: id,
  state: state,
  percent: percent,
  url: 'https://example.invalid/export-$id.zip',
  sizeBytes: sizeBytes,
  tableCount: tableCount,
  tables: const ['heart_rate', 'sleep'],
  error: error,
);

/// A zip the phone capability returns, with known bytes.
BackupZip rangeZip() => const BackupZip(
  fileName: 'hl-export-30d.zip',
  dayKey: '2026-12-05',
  sizeBytes: 6200000,
  zipBase64: 'UEsFBgAAAAAAAAAAAAAAAAAAAAAAAA==',
);

void registerDataExportFallbacks() {
  registerFallbackValue(rangeZip());
  registerFallbackValue(const CapabilityUnavailable('backup-zip'));
}
