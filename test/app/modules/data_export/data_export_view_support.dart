import 'dart:typed_data';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/backup_save_status.dart';
import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/modules/data_export/controllers/data_export_controller.dart';

import 'data_export_test_support.dart';

/// 15:00 IST on 30 November 2026, the clock every frame is drawn on.
final DateTime dataExportViewNow = DateTime.utc(2026, 11, 30, 9, 30);

/// The range export job OpenPencil's exporting frame draws: 62% of 5 tables.
ExportJob dataExportRunningJob() => const ExportJob(
  jobId: 'exp_09',
  state: ExportState.running,
  percent: 62,
  tableCount: 5,
  tables: ['heart_rate', 'sleep', 'stress', 'steps', 'hrv'],
);

/// The range export job OpenPencil's ready frame draws: 5 tables, 6.2 MB.
ExportJob dataExportReadyJob() => const ExportJob(
  jobId: 'exp_09',
  state: ExportState.ready,
  percent: 100,
  url: 'https://example.invalid/export-exp_09.zip',
  sizeBytes: 6200000,
  tableCount: 5,
  tables: ['heart_rate', 'sleep', 'stress', 'steps', 'hrv'],
);

/// The range export job OpenPencil's failed frame draws.
ExportJob dataExportFailedJob() => const ExportJob(
  jobId: 'exp_09',
  state: ExportState.failed,
  percent: 0,
  tableCount: 5,
  error: 'server_error',
);

/// Registers a Data export controller over the mocks and lays the fields
/// the view reads on top, without a network call.
class DataExportViewFixture {
  DataExportViewFixture._({
    required this.controller,
    required this.exports,
    required this.capabilities,
    this.job,
    this.range = ExportRange.days30,
    this.sheetOpen = false,
    this.offline = false,
    this.saved = false,
    this.actionFailure,
  });

  final DataExportController controller;
  final MockExportService exports;
  final MockBackupCapabilities capabilities;
  final ExportJob? job;
  final ExportRange range;
  final bool sheetOpen;
  final bool offline;
  final bool saved;
  final ExportActionFailure? actionFailure;

  DataExportController put() {
    Get.put<DataExportController>(controller);
    controller.job.value = job;
    controller.range.value = range;
    controller.customSheetOpen.value = sheetOpen;
    controller.saved.value = saved;
    controller.actionFailure.value = actionFailure;
    if (sheetOpen) {
      controller.openCustomRange();
      controller.setCustomFrom('2026-11-01');
      controller.setCustomTo('2026-11-30');
    }
    return controller;
  }

  /// A controller over the mocks, with the download and save capabilities
  /// stubbed to succeed.
  static DataExportViewFixture build({
    ExportJob? job,
    ExportRange range = ExportRange.days30,
    bool sheetOpen = false,
    bool offline = false,
    bool saved = false,
    ExportActionFailure? actionFailure,
  }) {
    final exports = MockExportService();
    final capabilities = MockBackupCapabilities();
    registerFallbackValue(Uint8List(0));
    registerFallbackValue(rangeZip());
    when(() => capabilities.downloadCopy()).thenAnswer((_) async => rangeZip());
    when(
      () => capabilities.saveCopy(zip: any(named: 'zip')),
    ).thenAnswer((_) async => const BackupSaveStatus(saved: true));
    when(
      () => exports.startRange(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async => dataExportReadyJob());
    when(
      () => exports.status(any()),
    ).thenAnswer((_) async => dataExportReadyJob());
    when(() => exports.cancel(any())).thenAnswer(
      (_) async => const ExportJob(
        jobId: 'exp_09',
        state: ExportState.failed,
        error: 'cancelled',
      ),
    );
    final connectivity = ConnectivityState();
    if (offline) connectivity.offline.value = true;
    final controller = dataExportController(
      exports: exports,
      capabilities: capabilities,
      connectivity: connectivity,
      now: () => dataExportViewNow,
    );
    return DataExportViewFixture._(
      controller: controller,
      exports: exports,
      capabilities: capabilities,
      job: job,
      range: range,
      sheetOpen: sheetOpen,
      offline: offline,
      saved: saved,
      actionFailure: actionFailure,
    );
  }

  /// The range picker: 30 days ending 5 Dec.
  factory DataExportViewFixture.rangePicker() => DataExportViewFixture.build();

  /// The custom range sheet over a 1 Nov to 30 Nov range.
  factory DataExportViewFixture.customRange() =>
      DataExportViewFixture.build(range: ExportRange.custom, sheetOpen: true);

  /// A job packing at 62%.
  factory DataExportViewFixture.exporting() =>
      DataExportViewFixture.build(job: dataExportRunningJob());

  /// The zip is ready to share.
  factory DataExportViewFixture.ready() =>
      DataExportViewFixture.build(job: dataExportReadyJob());

  /// The last job failed on the server.
  factory DataExportViewFixture.failed() =>
      DataExportViewFixture.build(job: dataExportFailedJob());

  /// The phone is offline with nothing running.
  factory DataExportViewFixture.offline() =>
      DataExportViewFixture.build(offline: true);
}
