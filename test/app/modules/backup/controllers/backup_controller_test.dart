import 'dart:async';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/backup_folder.dart';
import 'package:heliolytics/app/data/models/backup_save_status.dart';
import 'package:heliolytics/app/data/models/backup_schedule_status.dart';
import 'package:heliolytics/app/data/models/backup_zip.dart';
import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/data/models/import_result.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/backup/backup_capabilities_service.dart';
import 'package:heliolytics/app/data/services/backup/backup_settings_storage.dart';
import 'package:heliolytics/app/modules/backup/controllers/backup_controller.dart';
import 'package:heliolytics/app/modules/backup/views/backup_copy.dart';

import '../backup_test_support.dart';
import '../../../../support/memory_settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockExportService exports;
  late MockImportService imports;
  late MockBackupCapabilities capabilities;
  late ConnectivityState connectivity;
  late RecordingSettingsPlatform store;
  late BackupSettingsStorage settings;

  setUpAll(() {
    registerFallbackValue(Uint8List(0));
  });

  setUp(() async {
    exports = MockExportService();
    imports = MockImportService();
    capabilities = MockBackupCapabilities();
    connectivity = ConnectivityState();
    store = RecordingSettingsPlatform();
    settings = BackupSettingsStorage(await openRecordingSettings(store));
    stubBackupServices(
      exports: exports,
      imports: imports,
      capabilities: capabilities,
    );
  });

  BackupController newController({DateTime Function()? now}) =>
      backupController(
        exports: exports,
        imports: imports,
        settings: settings,
        capabilities: capabilities,
        connectivity: connectivity,
        now: now,
      );

  const ApiException server = ApiException(
    type: ApiFailureType.serverError,
    path: '/api/exports',
  );

  group('state', () {
    test('the usual screen needs a chosen folder, the daily copy on and a '
        'written copy', () async {
      await settings.setDaily(true);
      await settings.setFolder('Documents/Heliolytics');
      await settings.setJobId('exp_01');
      when(() => exports.status('exp_01')).thenAnswer((_) async => backupJob());
      final controller = newController();

      await controller.load();

      expect(controller.statusError, isNull);
      expect(controller.pageState, BackupPageState.on);
      controller.onClose();
    });

    test('first use: daily off and no copy yet', () async {
      when(() => exports.status(any())).thenAnswer((_) async => backupJob());
      final controller = newController();

      await controller.load();

      expect(controller.pageState, BackupPageState.firstUse);
      expect(controller.hasCopies, isFalse);
      controller.onClose();
    });

    test('choose folder when the folder sheet is open', () {
      final controller = newController();

      controller.openFolderPicker();

      expect(controller.pageState, BackupPageState.chooseFolder);
      controller.cancelFolderPicker();
      expect(controller.pageState, BackupPageState.firstUse);
      controller.onClose();
    });

    test('running while the job packs its zip', () async {
      await settings.setJobId('exp_01');
      when(() => exports.status('exp_01')).thenAnswer(
        (_) async => backupJob(state: ExportState.running, percent: 62),
      );
      final controller = newController();

      await controller.load();

      expect(controller.pageState, BackupPageState.running);
      expect(controller.percent, 62);
      expect(controller.packedTables, 19);
      controller.onClose();
    });

    test('a start that is already ready shows packed, not backed up', () async {
      when(() => exports.startDaily()).thenAnswer((_) async => backupJob());
      final controller = newController();

      await controller.startBackup();

      expect(controller.pageState, BackupPageState.ready);
      expect(controller.done, isFalse);
      controller.onClose();
    });

    test('restore list when the restore sheet is open', () {
      final controller = newController();

      controller.openRestore();

      expect(controller.pageState, BackupPageState.restoreList);
      controller.closeRestore();
      expect(controller.pageState, BackupPageState.firstUse);
      controller.onClose();
    });

    test('restore confirm when a copy is picked', () {
      final controller = newController();

      controller.selectCopy(run());

      expect(controller.pageState, BackupPageState.restoreConfirm);
      expect(controller.pendingRestore.value?.dayKey, '2026-12-05');
      expect(controller.pendingRestore.value?.fileName, 'hl-2026-12-05.zip');
      controller.onClose();
    });

    test('restored when a restore finishes', () async {
      final controller = newController();
      controller.selectCopy(run());

      await controller.confirmRestore();

      expect(controller.importResult.value?.records, 4120);
      expect(controller.pageState, BackupPageState.restored);
      controller.dismissRestored();
      expect(controller.pageState, BackupPageState.firstUse);
      controller.onClose();
    });

    test('failed when the last run failed, with its reason', () async {
      await settings.setDaily(true);
      await settings.setJobId('exp_01');
      when(() => exports.status('exp_01')).thenAnswer(
        (_) async => backupJob(lastOk: false, lastErrorCode: 'folder_missing'),
      );
      final controller = newController();

      await controller.load();

      expect(controller.pageState, BackupPageState.failed);
      expect(controller.failure, BackupFailure.folderMissing);
      expect(controller.missedCount, 1);
      controller.onClose();
    });

    test('a cancelled run is not a failure', () async {
      await settings.setDaily(true);
      await settings.setJobId('exp_01');
      when(() => exports.status('exp_01')).thenAnswer(
        (_) async => backupJob(lastOk: false, lastErrorCode: 'cancelled'),
      );
      final controller = newController();

      await controller.load();

      expect(controller.failed, isFalse);
      expect(controller.failure, isNull);
      expect(controller.pageState, BackupPageState.on);
      controller.onClose();
    });

    test('offline while the phone shows saved labels', () async {
      await settings.setDaily(true);
      await settings.setJobId('exp_01');
      when(() => exports.status('exp_01')).thenAnswer((_) async => backupJob());
      final controller = newController();
      await controller.load();

      connectivity.offline.value = true;

      expect(controller.pageState, BackupPageState.offline);
      controller.onClose();
    });

    test('a finished restore outranks a running job', () async {
      when(
        () => exports.startDaily(),
      ).thenAnswer((_) async => backupJob(state: ExportState.running));
      final controller = newController();
      await controller.startBackup();
      controller.importResult.value = const ImportResult(
        records: 1,
        settings: 1,
        skipped: 0,
      );

      expect(controller.pageState, BackupPageState.restored);
      controller.onClose();
    });

    test('a picked copy outranks a running job', () async {
      when(
        () => exports.startDaily(),
      ).thenAnswer((_) async => backupJob(state: ExportState.running));
      final controller = newController();
      await controller.startBackup();
      controller.selectCopy(run());

      expect(controller.pageState, BackupPageState.restoreConfirm);
      controller.onClose();
    });

    test('a running job outranks the done screen', () async {
      when(
        () => exports.startDaily(),
      ).thenAnswer((_) async => backupJob(state: ExportState.running));
      final controller = newController();
      await controller.startBackup();
      controller.justCompleted.value = true;

      expect(controller.pageState, BackupPageState.running);
      controller.onClose();
    });

    test('a failed run outranks offline', () async {
      await settings.setDaily(true);
      await settings.setJobId('exp_01');
      when(() => exports.status('exp_01')).thenAnswer(
        (_) async => backupJob(lastOk: false, lastErrorCode: 'disk_full'),
      );
      final controller = newController();
      await controller.load();

      connectivity.offline.value = true;

      expect(controller.pageState, BackupPageState.failed);
      expect(controller.failure, BackupFailure.noSpace);
      controller.onClose();
    });

    test('offline outranks first use', () {
      final controller = newController();

      connectivity.offline.value = true;

      expect(controller.pageState, BackupPageState.offline);
      controller.onClose();
    });
  });

  group('load', () {
    test('no stored job reads nothing', () async {
      final controller = newController();

      await controller.load();

      expect(controller.currentJob, isNull);
      verifyNever(() => exports.status(any()));
      controller.onClose();
    });

    test('a stored job is read once', () async {
      await settings.setJobId('exp_01');
      when(() => exports.status('exp_01')).thenAnswer((_) async => backupJob());
      final controller = newController();

      await controller.load();

      expect(controller.currentJob?.jobId, 'exp_01');
      expect(controller.savedCount, 1);
      verify(() => exports.status('exp_01')).called(1);
      controller.onClose();
    });

    test(
      'a failed read keeps the last job and marks the page failed',
      () async {
        await settings.setJobId('exp_01');
        when(
          () => exports.status('exp_01'),
        ).thenAnswer((_) async => backupJob());
        final controller = newController();
        await controller.load();

        when(() => exports.status('exp_01')).thenThrow(server);
        await controller.load();

        expect(controller.currentJob?.jobId, 'exp_01');
        expect(controller.statusError, isNotNull);
        expect(controller.pageState, BackupPageState.failed);
        expect(controller.failure, BackupFailure.server);
        controller.onClose();
      },
    );

    test('Retry reads the stored job again after a failed read', () async {
      await settings.setJobId('exp_01');
      when(() => exports.status('exp_01')).thenThrow(server);
      final controller = newController();
      await controller.load();
      expect(controller.statusError, isNotNull);

      when(() => exports.status('exp_01')).thenAnswer((_) async => backupJob());
      await controller.retry();

      expect(controller.statusError, isNull);
      expect(controller.currentJob?.jobId, 'exp_01');
      verifyNever(() => exports.startDaily());
      controller.onClose();
    });

    test('a reply for a job that is no longer stored is dropped', () async {
      await settings.setJobId('exp_01');
      final pending = Completer<ExportJob>();
      when(() => exports.status('exp_01')).thenAnswer((_) => pending.future);
      final controller = newController();

      final loading = controller.load();
      await Future<void>.delayed(Duration.zero);
      await settings.setJobId('exp_02');
      pending.complete(backupJob());
      await loading;

      expect(controller.currentJob, isNull);
      controller.onClose();
    });

    test('a not configured read is not configured', () async {
      await settings.setJobId('exp_01');
      when(() => exports.status('exp_01')).thenThrow(
        const ApiException(type: ApiFailureType.notConfigured, path: '/api'),
      );
      final controller = newController();

      await controller.load();

      expect(controller.statusError, isA<ApiException>());
      controller.onClose();
    });
  });

  group('start', () {
    test('stores the job id only after the POST returns', () async {
      final pending = Completer<ExportJob>();
      when(() => exports.startDaily()).thenAnswer((_) => pending.future);
      final controller = newController();

      final starting = controller.startBackup();
      await Future<void>.delayed(Duration.zero);
      expect(controller.starting.value, isTrue);
      expect(controller.pageState, BackupPageState.running);
      expect(settings.jobId.value, isNull);
      expect(
        store.log.contains('write:${BackupSettingsStorage.jobIdKey}'),
        isFalse,
      );

      pending.complete(backupJob(id: 'exp_09', state: ExportState.running));
      await starting;

      expect(settings.jobId.value, 'exp_09');
      expect(controller.currentJob?.jobId, 'exp_09');
      controller.onClose();
    });

    test(
      'a failed POST keeps the previous job and carries the error',
      () async {
        await settings.setDaily(true);
        await settings.setJobId('exp_01');
        when(
          () => exports.status('exp_01'),
        ).thenAnswer((_) async => backupJob());
        final controller = newController();
        await controller.load();

        when(() => exports.startDaily()).thenThrow(server);
        await controller.startBackup();

        expect(controller.currentJob?.jobId, 'exp_01');
        expect(settings.jobId.value, 'exp_01');
        expect(controller.starting.value, isFalse);
        expect(controller.pageState, BackupPageState.failed);
        expect(controller.failure, BackupFailure.server);
        controller.onClose();
      },
    );

    test('Retry after a failed POST sends the same POST again', () async {
      when(() => exports.startDaily()).thenThrow(server);
      final controller = newController();
      await controller.startBackup();

      when(
        () => exports.startDaily(),
      ).thenAnswer((_) async => backupJob(state: ExportState.running));
      await controller.retry();

      verify(() => exports.startDaily()).called(2);
      expect(controller.currentJob?.jobId, 'exp_01');
      controller.onClose();
    });

    test('a second tap while starting does nothing', () async {
      final pending = Completer<ExportJob>();
      when(() => exports.startDaily()).thenAnswer((_) => pending.future);
      final controller = newController();

      final first = controller.startBackup();
      final second = controller.startBackup();
      await Future<void>.delayed(Duration.zero);
      pending.complete(backupJob());
      await Future.wait([first, second]);

      verify(() => exports.startDaily()).called(1);
      expect(controller.pageState, BackupPageState.ready);
      controller.onClose();
    });

    test('a tap while a job runs does nothing', () async {
      await settings.setJobId('exp_01');
      when(
        () => exports.status('exp_01'),
      ).thenAnswer((_) async => backupJob(state: ExportState.running));
      final controller = newController();
      await controller.load();

      await controller.startBackup();

      verifyNever(() => exports.startDaily());
      controller.onClose();
    });
  });

  group('cancel', () {
    ExportJob cancelledJob() => backupJob(
      id: 'exp_09',
      state: ExportState.failed,
      error: 'cancelled',
      lastOk: false,
      lastErrorCode: 'cancelled',
      percent: 62,
    );

    test('cancels a running job and applies the stopped job', () async {
      await settings.setDaily(true);
      when(() => exports.startDaily()).thenAnswer(
        (_) async => backupJob(id: 'exp_09', state: ExportState.running),
      );
      when(
        () => exports.cancel('exp_09'),
      ).thenAnswer((_) async => cancelledJob());
      final controller = newController();
      await controller.startBackup();

      await controller.cancel();

      expect(controller.currentJob?.isFailed, isTrue);
      expect(controller.currentJob?.error, 'cancelled');
      expect(controller.cancelling.value, isFalse);
      expect(controller.isRunning, isFalse);
      expect(controller.failed, isFalse);
      expect(controller.pageState, BackupPageState.on);
      verify(() => exports.cancel('exp_09')).called(1);
      controller.onClose();
    });

    test('a second cancel while the first runs does nothing', () async {
      await settings.setDaily(true);
      when(() => exports.startDaily()).thenAnswer(
        (_) async => backupJob(id: 'exp_09', state: ExportState.running),
      );
      final pending = Completer<ExportJob>();
      when(() => exports.cancel('exp_09')).thenAnswer((_) => pending.future);
      final controller = newController();
      await controller.startBackup();

      final first = controller.cancel();
      await Future<void>.delayed(Duration.zero);
      final second = controller.cancel();
      pending.complete(cancelledJob());
      await Future.wait([first, second]);

      verify(() => exports.cancel('exp_09')).called(1);
      expect(controller.cancelling.value, isFalse);
      controller.onClose();
    });

    test('a failed cancel keeps the job and resumes polling', () {
      fakeAsync((async) {
        var reads = 0;
        when(() => exports.startDaily()).thenAnswer(
          (_) async => backupJob(id: 'exp_09', state: ExportState.running),
        );
        when(
          () => exports.cancel('exp_09'),
        ).thenAnswer((_) async => throw server);
        when(() => exports.status('exp_09')).thenAnswer((_) async {
          reads++;
          return backupJob(id: 'exp_09', state: ExportState.running);
        });
        final controller = newController();
        controller.startBackup();
        async.flushMicrotasks();

        controller.cancel();
        async.flushMicrotasks();

        expect(controller.cancelError, isNotNull);
        expect(controller.cancelling.value, isFalse);
        expect(controller.pageState, BackupPageState.running);
        expect(reads, 0);

        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        expect(reads, 1);
        controller.onClose();
      });
    });

    test('a reconnect during a cancel starts no read and a late running '
        'reply is dropped', () {
      fakeAsync((async) {
        when(() => exports.startDaily()).thenAnswer(
          (_) async => backupJob(id: 'exp_09', state: ExportState.running),
        );
        final reads = <String>[];
        when(() => exports.status('exp_09')).thenAnswer((_) async {
          reads.add('status');
          return backupJob(id: 'exp_09', state: ExportState.running);
        });
        final pendingCancel = Completer<ExportJob>();
        when(
          () => exports.cancel('exp_09'),
        ).thenAnswer((_) => pendingCancel.future);
        final controller = newController();
        controller.startBackup();
        async.flushMicrotasks();
        final beforeCancel = reads.length;

        connectivity.offline.value = true;
        async.flushMicrotasks();
        controller.cancel();
        async.flushMicrotasks();
        connectivity.offline.value = false;
        async.flushMicrotasks();

        expect(reads.length, beforeCancel, reason: 'no read during a cancel');

        pendingCancel.complete(
          backupJob(id: 'exp_09', state: ExportState.running),
        );
        async.flushMicrotasks();

        expect(controller.cancelling.value, isFalse);
        expect(controller.currentJob?.isRunning, isTrue);
        expect(reads.length, beforeCancel);
        controller.onClose();
      });
    });

    test('a late status reply after a cancel is dropped', () {
      fakeAsync((async) {
        when(() => exports.startDaily()).thenAnswer(
          (_) async => backupJob(id: 'exp_09', state: ExportState.running),
        );
        final pending = Completer<ExportJob>();
        when(() => exports.status('exp_09')).thenAnswer((_) => pending.future);
        when(
          () => exports.cancel('exp_09'),
        ).thenAnswer((_) async => cancelledJob());
        final controller = newController();
        controller.startBackup();
        async.flushMicrotasks();

        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        controller.cancel();
        async.flushMicrotasks();
        expect(controller.currentJob?.error, 'cancelled');

        pending.complete(backupJob(id: 'exp_09', state: ExportState.running));
        async.flushMicrotasks();

        expect(controller.currentJob?.error, 'cancelled');
        expect(controller.isRunning, isFalse);
        controller.onClose();
      });
    });
  });

  group('polling', () {
    test('reads the job every two seconds and stops when ready', () {
      fakeAsync((async) {
        var calls = 0;
        when(() => exports.startDaily()).thenAnswer(
          (_) async => backupJob(id: 'exp_09', state: ExportState.running),
        );
        when(() => exports.status('exp_09')).thenAnswer((_) async {
          calls++;
          return calls < 3
              ? backupJob(
                  id: 'exp_09',
                  state: ExportState.running,
                  percent: 20 * calls,
                )
              : backupJob(id: 'exp_09');
        });
        final controller = newController();

        controller.startBackup();
        async.flushMicrotasks();
        expect(controller.pageState, BackupPageState.running);

        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        expect(calls, 1);
        expect(controller.percent, 20);

        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        expect(calls, 2);

        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        expect(calls, 3);
        expect(controller.pageState, BackupPageState.ready);

        async.elapse(const Duration(seconds: 10));
        async.flushMicrotasks();
        expect(calls, 3);
        controller.onClose();
      });
    });

    test('stops when a read fails', () {
      fakeAsync((async) {
        var calls = 0;
        when(() => exports.startDaily()).thenAnswer(
          (_) async => backupJob(id: 'exp_09', state: ExportState.running),
        );
        when(() => exports.status('exp_09')).thenAnswer((_) async {
          calls++;
          throw server;
        });
        final controller = newController();

        controller.startBackup();
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();

        expect(controller.pageState, BackupPageState.failed);
        expect(calls, 1);
        async.elapse(const Duration(seconds: 10));
        async.flushMicrotasks();
        expect(calls, 1);
        controller.onClose();
      });
    });

    test('stops when the screen closes', () {
      fakeAsync((async) {
        when(() => exports.startDaily()).thenAnswer(
          (_) async => backupJob(id: 'exp_09', state: ExportState.running),
        );
        when(() => exports.status('exp_09')).thenAnswer(
          (_) async => backupJob(id: 'exp_09', state: ExportState.running),
        );
        final controller = newController();
        controller.startBackup();
        async.flushMicrotasks();

        controller.onClose();
        async.elapse(const Duration(seconds: 10));
        async.flushMicrotasks();

        verifyNever(() => exports.status(any()));
      });
    });

    test('pauses offline and resumes on reconnect', () {
      fakeAsync((async) {
        var calls = 0;
        when(() => exports.startDaily()).thenAnswer(
          (_) async => backupJob(id: 'exp_09', state: ExportState.running),
        );
        when(() => exports.status('exp_09')).thenAnswer((_) async {
          calls++;
          return backupJob(id: 'exp_09', state: ExportState.running);
        });
        final controller = newController();
        controller.onInit();
        async.flushMicrotasks();
        controller.startBackup();
        async.flushMicrotasks();

        connectivity.offline.value = true;
        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        expect(calls, 0);

        connectivity.offline.value = false;
        async.flushMicrotasks();
        expect(calls, 1);

        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        expect(calls, 2);
        controller.onClose();
      });
    });

    test('a poll reply for another job is dropped', () {
      fakeAsync((async) {
        when(() => exports.startDaily()).thenAnswer(
          (_) async => backupJob(id: 'exp_09', state: ExportState.running),
        );
        final pending = Completer<ExportJob>();
        when(() => exports.status('exp_09')).thenAnswer((_) => pending.future);
        final controller = newController();
        controller.startBackup();
        async.flushMicrotasks();

        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        settings.setJobId('exp_10');
        pending.complete(backupJob(id: 'exp_09'));
        async.flushMicrotasks();

        expect(controller.currentJob?.jobId, 'exp_09');
        expect(controller.pageState, BackupPageState.running);
        controller.onClose();
      });
    });

    test('a job first loaded offline resumes polling on reconnect', () {
      fakeAsync((async) {
        var calls = 0;
        when(() => exports.status('exp_01')).thenAnswer((_) async {
          calls++;
          return backupJob(id: 'exp_01', state: ExportState.running);
        });
        settings.jobId.value = 'exp_01';
        connectivity.offline.value = true;
        final controller = newController();
        controller.onInit();
        async.flushMicrotasks();

        expect(calls, 1);
        expect(controller.pageState, BackupPageState.offline);
        async.elapse(const Duration(seconds: 6));
        async.flushMicrotasks();
        expect(calls, 1);

        connectivity.offline.value = false;
        async.flushMicrotasks();
        expect(calls, 2);

        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        expect(calls, 3);
        controller.onClose();
      });
    });

    test('offline shows its Retry before a running job', () {
      fakeAsync((async) {
        when(
          () => exports.status('exp_01'),
        ).thenAnswer((_) async => backupJob(id: 'exp_01', state: ExportState.running));
        settings.jobId.value = 'exp_01';
        final controller = newController();
        controller.onInit();
        async.flushMicrotasks();
        expect(controller.pageState, BackupPageState.running);

        connectivity.offline.value = true;

        expect(controller.isRunning, isTrue);
        expect(controller.pageState, BackupPageState.offline);
        controller.onClose();
      });
    });
  });

  group('restore', () {
    test('a picked file shows its confirm and uploads its bytes', () async {
      final controller = newController();

      await controller.selectFile();

      expect(controller.pendingRestore.value?.fileName, 'hl-2026-12-04.zip');
      expect(controller.pendingRestore.value?.dayKey, '2026-12-04');
      expect(controller.pageState, BackupPageState.restoreConfirm);

      await controller.confirmRestore();

      expect(controller.pageState, BackupPageState.restored);
      verify(() => imports.uploadZip(any())).called(1);
      controller.onClose();
    });

    test(
      'a listed copy downloads once and reuses the bytes on Retry',
      () async {
        var attempt = 0;
        final sent = <Uint8List>[];
        when(() => imports.uploadZip(any())).thenAnswer((invocation) async {
          sent.add(invocation.positionalArguments.first as Uint8List);
          attempt++;
          if (attempt == 1) throw server;
          return const ImportResult(records: 4120, settings: 12, skipped: 0);
        });
        final controller = newController();
        controller.selectCopy(run());

        await controller.confirmRestore();
        expect(controller.pageState, BackupPageState.restoreConfirm);
        expect(controller.uploadError, isNotNull);
        expect(controller.importResult.value, isNull);

        await controller.confirmRestore();

        expect(controller.pageState, BackupPageState.restored);
        expect(sent, hasLength(2));
        expect(identical(sent[0], sent[1]), isTrue);
        verify(() => capabilities.downloadCopy(copy: any(named: 'copy'))).called(
          1,
        );
        controller.onClose();
      },
    );

    test('a second confirm while uploading does nothing', () async {
      final pending = Completer<ImportResult>();
      when(() => imports.uploadZip(any())).thenAnswer((_) => pending.future);
      final controller = newController();
      controller.selectCopy(run());

      final first = controller.confirmRestore();
      await Future<void>.delayed(Duration.zero);
      expect(controller.uploading.value, isTrue);
      final second = controller.confirmRestore();
      pending.complete(
        const ImportResult(records: 4120, settings: 12, skipped: 0),
      );
      await Future.wait([first, second]);

      verify(() => imports.uploadZip(any())).called(1);
      expect(controller.pageState, BackupPageState.restored);
      controller.onClose();
    });

    test('Cancel on the confirm returns to the list', () {
      final controller = newController();
      controller.selectCopy(run());

      controller.cancelRestore();

      expect(controller.pendingRestore.value, isNull);
      expect(controller.pageState, BackupPageState.restoreList);
      controller.onClose();
    });

    test('a restore shows the counts the server returned', () async {
      final controller = newController();
      controller.selectCopy(run());

      await controller.confirmRestore();

      expect(controller.importResult.value?.records, 4120);
      expect(controller.importResult.value?.settings, 12);
      expect(controller.restoredFrom.value?.dayKey, '2026-12-05');
      controller.onClose();
    });
  });

  group('no phone capabilities outside demo', () {
    // The real capabilities land before `main`; until then a build that is not
    // demo fails every one of them instead of reporting a sample as success.
    setUp(() {
      when(() => capabilities.available).thenReturn(false);
      when(() => capabilities.pickFolder()).thenThrow(
        const CapabilityUnavailable(BackupCapabilitiesService.folderCapability),
      );
      when(
        () => capabilities.scheduleDaily(enabled: any(named: 'enabled')),
      ).thenThrow(
        const CapabilityUnavailable(
          BackupCapabilitiesService.scheduleCapability,
        ),
      );
      when(() => capabilities.pickRestoreFile()).thenThrow(
        const CapabilityUnavailable(BackupCapabilitiesService.zipCapability),
      );
      when(
        () => capabilities.downloadCopy(copy: any(named: 'copy')),
      ).thenThrow(
        const CapabilityUnavailable(BackupCapabilitiesService.zipCapability),
      );
      when(() => capabilities.saveCopy(zip: any(named: 'zip'))).thenThrow(
        const CapabilityUnavailable(BackupCapabilitiesService.saveCapability),
      );
    });

    test('turning the daily copy on fails visibly and stays off', () async {
      final controller = newController();

      await controller.setDaily(true);

      expect(controller.daily, isFalse);
      expect(controller.failedAction, BackupFailedAction.daily);
      expect(controller.actionError, isA<CapabilityUnavailable>());
      expect(
        BackupCopy.actionReason(
          controller.failedAction,
          controller.actionError,
        ),
        contains(BackupCopy.actionUnavailable),
      );
      expect(store.log, isEmpty);
      controller.onClose();
    });

    test('picking a folder closes the sheet and shows its error', () async {
      final controller = newController();
      controller.openFolderPicker();

      await controller.useFolder();

      expect(controller.folder, isNull);
      expect(controller.failedAction, BackupFailedAction.folder);
      expect(controller.pickingFolder.value, isFalse);
      expect(controller.actionError, isA<CapabilityUnavailable>());
      controller.onClose();
    });

    test('saving a copy reports failure, never Backed up', () async {
      await settings.setJobId('exp_01');
      when(() => exports.status('exp_01')).thenAnswer((_) async => backupJob());
      final controller = newController();
      await controller.load();

      await controller.saveCopy();

      expect(controller.savedCopy.value, isFalse);
      expect(controller.justCompleted.value, isFalse);
      expect(controller.pageState, isNot(BackupPageState.done));
      expect(controller.failedAction, BackupFailedAction.saveCopy);
      controller.onClose();
    });

    test('restoring a listed copy never uploads and shows the error', () async {
      final controller = newController();
      controller.selectCopy(run());

      await controller.confirmRestore();

      expect(controller.importResult.value, isNull);
      expect(controller.pageState, BackupPageState.restoreConfirm);
      expect(controller.uploadError, isA<CapabilityUnavailable>());
      verifyNever(() => imports.uploadZip(any()));
      controller.onClose();
    });

    test('picking a restore file never uploads and shows the error', () async {
      final controller = newController();

      await controller.selectFile();

      expect(controller.pendingRestore.value, isNull);
      expect(controller.uploadError, isA<CapabilityUnavailable>());
      verifyNever(() => imports.uploadZip(any()));
      controller.onClose();
    });
  });

  group('settings', () {
    void logSchedule() {
      when(
        () => capabilities.scheduleDaily(enabled: any(named: 'enabled')),
      ).thenAnswer((invocation) async {
        final enabled = invocation.namedArguments[#enabled] as bool;
        store.log.add('schedule:$enabled');
        return const BackupScheduleStatus(scheduled: true);
      });
    }

    test('turning the daily copy on schedules first, then writes', () async {
      logSchedule();
      final controller = newController();

      await controller.setDaily(true);

      expect(store.log, ['schedule:true', 'write:backup_daily']);
      expect(controller.daily, isTrue);
      expect(controller.scheduleError, isNull);
      controller.onClose();
    });

    test('a schedule failure leaves the switch off', () async {
      when(
        () => capabilities.scheduleDaily(enabled: any(named: 'enabled')),
      ).thenThrow(server);
      final controller = newController();

      await controller.setDaily(true);

      expect(controller.daily, isFalse);
      expect(controller.scheduleError, isNotNull);
      expect(store.log, isEmpty);
      controller.onClose();
    });

    test(
      'a failed write after scheduling cancels the schedule again',
      () async {
        store.failKeys.add(BackupSettingsStorage.dailyKey);
        logSchedule();
        final controller = newController();

        await controller.setDaily(true);

        expect(controller.daily, isFalse);
        expect(controller.switchError, isNotNull);
        expect(store.log, ['schedule:true', 'schedule:false']);
        controller.onClose();
      },
    );

    test(
      'turning the daily copy off cancels the schedule, then writes',
      () async {
        await settings.setDaily(true);
        store.log.clear();
        logSchedule();
        final controller = newController();

        await controller.setDaily(false);

        expect(store.log, ['schedule:false', 'write:backup_daily']);
        expect(controller.daily, isFalse);
        controller.onClose();
      },
    );

    test('a failed schedule cancel leaves the switch on', () async {
      await settings.setDaily(true);
      store.log.clear();
      when(
        () => capabilities.scheduleDaily(enabled: any(named: 'enabled')),
      ).thenThrow(server);
      final controller = newController();

      await controller.setDaily(false);

      expect(controller.daily, isTrue);
      expect(controller.scheduleError, isNotNull);
      expect(store.log, isEmpty);
      controller.onClose();
    });

    test('a failed off write puts the schedule back', () async {
      await settings.setDaily(true);
      store.log.clear();
      store.failKeys.add(BackupSettingsStorage.dailyKey);
      logSchedule();
      final controller = newController();

      await controller.setDaily(false);

      expect(controller.daily, isTrue);
      expect(controller.switchError, isNotNull);
      expect(store.log, ['schedule:false', 'schedule:true']);
      controller.onClose();
    });

    test('choosing a folder stores it, then refreshes the schedule', () async {
      await settings.setDaily(true);
      store.log.clear();
      logSchedule();
      final controller = newController();
      controller.openFolderPicker();

      await controller.useFolder();

      expect(controller.folder, 'Documents/Heliolytics');
      expect(controller.hasFolder, isTrue);
      expect(controller.pickingFolder.value, isFalse);
      expect(store.log, ['write:backup_folder', 'schedule:true']);
      controller.onClose();
    });

    test('choosing a folder with the switch off skips the schedule', () async {
      final controller = newController();
      controller.openFolderPicker();

      await controller.useFolder();

      expect(controller.folder, 'Documents/Heliolytics');
      expect(controller.pickingFolder.value, isFalse);
      verifyNever(
        () => capabilities.scheduleDaily(enabled: any(named: 'enabled')),
      );
      controller.onClose();
    });

    test('a second save copy tap while one runs does nothing', () async {
      await settings.setJobId('exp_01');
      when(() => exports.status('exp_01')).thenAnswer((_) async => backupJob());
      final controller = newController();
      await controller.load();
      final pending = Completer<void>();
      when(() => capabilities.saveCopy(zip: any(named: 'zip'))).thenAnswer((
        _,
      ) async {
        await pending.future;
        return const BackupSaveStatus(saved: true);
      });

      final first = controller.saveCopy();
      final second = controller.saveCopy();
      pending.complete();
      await Future.wait([first, second]);

      verify(() => capabilities.saveCopy(zip: any(named: 'zip'))).called(1);
      expect(controller.savedCopy.value, isTrue);
      expect(controller.pageState, BackupPageState.done);
      controller.onClose();
    });
  });

  group('single flight', () {
    test('a second On tap while the first runs does nothing', () async {
      final pending = Completer<BackupScheduleStatus>();
      when(
        () => capabilities.scheduleDaily(enabled: any(named: 'enabled')),
      ).thenAnswer((_) => pending.future);
      final controller = newController();

      final first = controller.setDaily(true);
      final second = controller.setDaily(true);
      pending.complete(const BackupScheduleStatus(scheduled: true));
      await Future.wait([first, second]);

      verify(
        () => capabilities.scheduleDaily(enabled: any(named: 'enabled')),
      ).called(1);
      expect(controller.daily, isTrue);
      expect(store.log, ['write:backup_daily']);
      controller.onClose();
    });

    test('a folder change waits for the Off to finish', () async {
      await settings.setDaily(true);
      store.log.clear();
      final pendingOff = Completer<BackupScheduleStatus>();
      when(
        () => capabilities.scheduleDaily(enabled: any(named: 'enabled')),
      ).thenAnswer((invocation) {
        final enabled = invocation.namedArguments[#enabled] as bool;
        store.log.add('schedule:$enabled');
        return enabled
            ? Future.value(const BackupScheduleStatus(scheduled: true))
            : pendingOff.future;
      });
      final controller = newController();

      final off = controller.setDaily(false);
      controller.openFolderPicker();
      final folder = controller.useFolder();
      await Future<void>.delayed(Duration.zero);
      expect(controller.daily, isTrue);
      expect(store.log, ['schedule:false']);

      pendingOff.complete(const BackupScheduleStatus(scheduled: true));
      await Future.wait([off, folder]);

      expect(controller.daily, isFalse);
      expect(store.log, [
        'schedule:false',
        'write:backup_daily',
        'write:backup_folder',
      ]);
      controller.onClose();
    });

    test('a rollback failure is reported after the switch error', () async {
      store.failKeys.add(BackupSettingsStorage.dailyKey);
      var calls = 0;
      when(
        () => capabilities.scheduleDaily(enabled: any(named: 'enabled')),
      ).thenAnswer((_) async {
        calls++;
        if (calls == 2) throw server;
        return const BackupScheduleStatus(scheduled: true);
      });
      final controller = newController();

      await controller.setDaily(true);

      expect(controller.switchError, isNotNull);
      expect(controller.scheduleRollbackError, isNotNull);
      expect(controller.daily, isFalse);
      controller.onClose();
    });

    test('a second folder pick while one runs does nothing', () async {
      final pick = Completer<BackupFolder>();
      var picks = 0;
      when(() => capabilities.pickFolder()).thenAnswer((_) {
        picks++;
        return pick.future;
      });
      final controller = newController();
      controller.openFolderPicker();

      final first = controller.useFolder();
      final second = controller.useFolder();
      pick.complete(const BackupFolder(path: 'Documents/Heliolytics'));
      await Future.wait([first, second]);

      expect(picks, 1);
      expect(controller.folder, 'Documents/Heliolytics');
      controller.onClose();
    });

    test('a file pick replaced by a listed copy is ignored', () async {
      final pick = Completer<BackupZip>();
      when(() => capabilities.pickRestoreFile()).thenAnswer((_) => pick.future);
      final controller = newController();
      controller.openRestore();
      final picking = controller.selectFile();
      final listed = run();
      controller.selectCopy(listed);

      pick.complete(backupZip());
      await picking;

      expect(identical(controller.pendingRestore.value?.run, listed), isTrue);
      expect(controller.pendingRestore.value?.file, isNull);
      controller.onClose();
    });

    test('a folder pick after the sheet was dismissed is ignored', () async {
      final pick = Completer<BackupFolder>();
      when(() => capabilities.pickFolder()).thenAnswer((_) => pick.future);
      final controller = newController();
      controller.openFolderPicker();
      final using = controller.useFolder();
      controller.cancelFolderPicker();

      pick.complete(const BackupFolder(path: 'Documents/Heliolytics'));
      await using;

      expect(controller.folder, isNull);
      expect(store.log, isEmpty);
      controller.onClose();
    });
  });

  group('selected copy', () {
    test('two history rows reach the service as different arguments', () async {
      final asked = <Object?>[];
      when(() => capabilities.downloadCopy(copy: any(named: 'copy'))).thenAnswer(
        (invocation) async {
          asked.add(invocation.namedArguments[#copy]);
          return backupZip();
        },
      );
      final controller = newController();
      final first = run(dayKey: '2026-12-05');
      final second = run(dayKey: '2026-12-02');
      controller.selectCopy(first);
      await controller.confirmRestore();
      controller.selectCopy(second);
      await controller.confirmRestore();

      expect(asked, hasLength(2));
      expect(identical(asked[0], asked[1]), isFalse);
      expect((asked[0]! as ExportRun).dayKey, '2026-12-05');
      expect((asked[1]! as ExportRun).dayKey, '2026-12-02');
      controller.onClose();
    });

    test('a retry after a failed upload sends the same bytes object', () async {
      final sent = <Uint8List>[];
      var attempt = 0;
      when(() => imports.uploadZip(any())).thenAnswer((invocation) async {
        sent.add(invocation.positionalArguments.first as Uint8List);
        attempt++;
        if (attempt == 1) throw server;
        return const ImportResult(records: 1, settings: 1, skipped: 0);
      });
      final controller = newController();
      controller.selectCopy(run());

      await controller.confirmRestore();
      await controller.confirmRestore();

      expect(sent, hasLength(2));
      expect(identical(sent[0], sent[1]), isTrue);
      verify(() => capabilities.downloadCopy(copy: any(named: 'copy'))).called(
        1,
      );
      controller.onClose();
    });

    test('a failed local write never shows Done or Backed up', () async {
      await settings.setJobId('exp_01');
      when(() => exports.status('exp_01')).thenAnswer((_) async => backupJob());
      when(() => capabilities.saveCopy(zip: any(named: 'zip'))).thenAnswer(
        (_) async => const BackupSaveStatus(saved: false),
      );
      final controller = newController();
      await controller.load();

      await controller.saveCopy();

      expect(controller.savedCopy.value, isFalse);
      expect(controller.justCompleted.value, isFalse);
      expect(controller.pageState, isNot(BackupPageState.done));
    });
  });
}
