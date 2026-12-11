import 'dart:typed_data';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/data/models/import_result.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/backup/backup_settings_storage.dart';
import 'package:heliolytics/app/modules/backup/controllers/backup_controller.dart';

import 'backup_test_support.dart';

/// 15:00 IST on 5 December 2026, the clock every frame is drawn on.
final DateTime backupViewNow = DateTime.utc(2026, 12, 5, 9, 30);

/// The Asia/Kolkata day every frame ends on.
const String backupViewToday = '2026-12-05';

/// An instant 03:00 IST on [dayKey].
DateTime backupViewAt(String dayKey, {int hour = 3, int minute = 0}) {
  final date = dayKeyToDate(dayKey);
  return date
      .subtract(const Duration(hours: 5, minutes: 30))
      .add(Duration(hours: hour, minutes: minute));
}

/// One copy on an Asia/Kolkata [dayKey], its run at 03:00 IST.
ExportRun backupViewRun(
  String dayKey, {
  bool ok = true,
  String? errorCode,
  int sizeBytes = 14200000,
  int tableCount = 31,
  int minute = 0,
}) => ExportRun(
  at: backupViewAt(dayKey, minute: minute),
  ok: ok,
  errorCode: errorCode,
  records: 120000,
  settings: 12,
  sizeBytes: sizeBytes,
  tableCount: tableCount,
);

/// The tables the Pen running frame names in its card foot.
const List<String> backupViewTables = [
  'heart_rate',
  'sleep',
  'stress',
  'steps',
  'spo2',
  'temperature',
  'hrv',
  'recovery',
  'sessions',
  'workouts',
  'tags',
  'notes',
  'weights',
  'vo2max',
  'respiratory',
  'calories',
  'activity',
  'floors',
  'sleep_stages',
  'sleep_score',
  'readiness',
  'stress_hourly',
  'hr_hourly',
  'spo2_hourly',
  'temp_hourly',
  'steps_hourly',
  'calories_hourly',
  'workout_sets',
  'workout_laps',
  'food',
  'water',
];

/// The 30-day history, oldest first. [none] and [missed] hold the day offsets
/// from today, where 0 is today; every other day holds a written copy.
List<ExportRun> backupViewPattern({
  Set<int> none = const {},
  Set<int> missed = const {},
  int days = 30,
  int sizeBytes = 14200000,
}) {
  final runs = <ExportRun>[];
  for (var offset = days - 1; offset >= 0; offset--) {
    if (none.contains(offset)) continue;
    final dayKey = shiftDayKey(backupViewToday, -offset);
    runs.add(
      backupViewRun(
        dayKey,
        ok: !missed.contains(offset),
        errorCode: missed.contains(offset) ? 'folder_missing' : null,
        sizeBytes: sizeBytes,
      ),
    );
  }
  return runs;
}

/// The ready job Pen's on, done and offline frames draw.
ExportJob backupViewOnJob() => ExportJob(
  jobId: 'exp_01',
  state: ExportState.ready,
  percent: 100,
  url: 'https://example.invalid/export.zip',
  sizeBytes: 14200000,
  tableCount: 31,
  tables: backupViewTables,
  runs30: backupViewPattern(
    none: {29, 28, 27, 26},
    missed: {1},
  ).reversed.toList(),
);

/// The copies the restore list draws, newest first.
List<ExportRun> backupViewCopies() => [
  backupViewRun('2026-12-05', minute: 2),
  backupViewRun('2026-12-04', minute: 1, sizeBytes: 14000000),
  backupViewRun('2026-12-03', minute: 4, sizeBytes: 13800000),
  backupViewRun('2026-12-02', minute: 2, sizeBytes: 13500000, tableCount: 30),
  backupViewRun('2026-12-01', minute: 3, sizeBytes: 14100000),
];

/// Registers a Backup controller over the mocks and lays the fields the view
/// reads on top, without a network call.
class BackupViewFixture {
  BackupViewFixture._({
    required this.controller,
    required this.exports,
    required this.imports,
    this.job,
    this.done = false,
    this.picking = false,
    this.restoreOpen = false,
    this.pendingRestore,
    this.result,
    this.restoredFrom,
    this.offline = false,
  });

  final BackupController controller;
  final MockExportService exports;
  final MockImportService imports;
  final ExportJob? job;
  final bool done;
  final bool picking;
  final bool restoreOpen;
  final RestoreTarget? pendingRestore;
  final ImportResult? result;
  final RestoreTarget? restoredFrom;
  final bool offline;

  BackupController put() {
    Get.put<BackupController>(controller);
    controller.job.value = job;
    controller.jobStatus.value = LoadStatus.ready;
    controller.justCompleted.value = done;
    controller.pickingFolder.value = picking;
    controller.restoreOpen.value = restoreOpen;
    controller.pendingRestore.value = pendingRestore;
    controller.importResult.value = result;
    controller.restoredFrom.value = restoredFrom;
    return controller;
  }

  /// A controller over the mocks, with the stored switch and folder set.
  static BackupViewFixture build({
    bool daily = true,
    String? folder = 'Documents/Heliolytics',
    ExportJob? job,
    bool done = false,
    bool picking = false,
    bool restoreOpen = false,
    RestoreTarget? pendingRestore,
    ImportResult? result,
    RestoreTarget? restoredFrom,
    bool offline = false,
  }) {
    final exports = MockExportService();
    final imports = MockImportService();
    final capabilities = MockBackupCapabilities();
    registerFallbackValue(Uint8List(0));
    stubBackupServices(
      exports: exports,
      imports: imports,
      capabilities: capabilities,
    );
    final settings = BackupSettingsStorage(RecordingKeyStore())
      ..daily.value = daily
      ..folder.value = folder;
    final connectivity = ConnectivityState();
    if (offline) connectivity.markSavedCopy(backupViewNow);
    final controller = backupController(
      exports: exports,
      imports: imports,
      settings: settings,
      capabilities: capabilities,
      connectivity: connectivity,
      now: () => backupViewNow,
    );
    return BackupViewFixture._(
      controller: controller,
      exports: exports,
      imports: imports,
      job: job,
      done: done,
      picking: picking,
      restoreOpen: restoreOpen,
      pendingRestore: pendingRestore,
      result: result,
      restoredFrom: restoredFrom,
      offline: offline,
    );
  }

  /// The on state: a folder, a good last copy and the 30-day history.
  factory BackupViewFixture.on() =>
      BackupViewFixture.build(job: backupViewOnJob());

  /// The folder sheet over a page with no folder yet.
  factory BackupViewFixture.chooseFolder() =>
      BackupViewFixture.build(folder: null, picking: true);

  /// A job packing 19 of its 31 tables.
  factory BackupViewFixture.running() => BackupViewFixture.build(
    job: ExportJob(
      jobId: 'exp_02',
      state: ExportState.running,
      percent: 62,
      tableCount: 31,
      tables: backupViewTables,
      runs30: backupViewPattern(
        none: {0, 1, 2, 3, 4, 5, 6, 7, 8, 9},
      ).reversed.toList(),
    ),
  );

  /// The copy that just finished.
  factory BackupViewFixture.done() =>
      BackupViewFixture.build(job: backupViewOnJob(), done: true);

  /// The restore list with five copies.
  factory BackupViewFixture.restoreList() {
    final runs = backupViewCopies();
    return BackupViewFixture.build(
      job: ExportJob(
        jobId: 'exp_01',
        state: ExportState.ready,
        percent: 100,
        sizeBytes: 14200000,
        tableCount: 31,
        runs30: runs,
      ),
      restoreOpen: true,
    );
  }

  /// The restore confirm over the list.
  factory BackupViewFixture.restoreConfirm() {
    final runs = backupViewCopies();
    return BackupViewFixture.build(
      job: ExportJob(
        jobId: 'exp_01',
        state: ExportState.ready,
        percent: 100,
        sizeBytes: 14200000,
        tableCount: 31,
        runs30: runs,
      ),
      pendingRestore: RestoreTarget.copy(runs[1]),
    );
  }

  /// A phone that never turned the daily copy on.
  factory BackupViewFixture.firstUse() =>
      BackupViewFixture.build(daily: false, folder: null);

  /// A last run that failed on a folder that is gone.
  factory BackupViewFixture.failed() => BackupViewFixture.build(
    job: ExportJob(
      jobId: 'exp_01',
      state: ExportState.ready,
      percent: 100,
      sizeBytes: 14200000,
      tableCount: 31,
      tables: backupViewTables,
      runs30: backupViewPattern(
        none: {29, 28, 27, 26},
        missed: {0, 1, 2},
      ).reversed.toList(),
    ),
  );

  /// A good last copy while the phone is offline.
  factory BackupViewFixture.offline() =>
      BackupViewFixture.build(job: backupViewOnJob(), offline: true);

  /// A finished restore.
  factory BackupViewFixture.restored() => BackupViewFixture.build(
    job: backupViewOnJob(),
    result: const ImportResult(records: 4120, settings: 12, skipped: 0),
    restoredFrom: RestoreTarget.copy(backupViewCopies()[1]),
  );
}
