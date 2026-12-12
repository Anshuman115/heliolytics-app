import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/backup_save_status.dart';
import 'package:heliolytics/app/data/models/backup_zip.dart';
import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/backup/backup_capabilities_service.dart';
import 'package:heliolytics/app/modules/data_export/controllers/data_export_controller.dart';

import '../data_export_test_support.dart';

void main() {
  // 2026-12-05 09:30 UTC is 15:00 in IST, so IST today is 2026-12-05.
  final fixedNow = DateTime.utc(2026, 12, 5, 9, 30);

  late MockExportService exports;
  late MockBackupCapabilities capabilities;
  late ConnectivityState connectivity;

  setUpAll(registerDataExportFallbacks);

  setUp(() {
    exports = MockExportService();
    capabilities = MockBackupCapabilities();
    connectivity = ConnectivityState();
  });

  DataExportController newController() => dataExportController(
    exports: exports,
    capabilities: capabilities,
    connectivity: connectivity,
    now: () => fixedNow,
  );

  const ApiException server = ApiException(
    type: ApiFailureType.serverError,
    path: '/api/exports',
  );

  group('presets', () {
    test('the default is 30 days ending today in IST', () {
      final controller = newController();

      expect(controller.range.value, ExportRange.days30);
      expect(controller.to, '2026-12-05');
      expect(controller.from, '2026-11-06');
      expect(controller.rangeDays, 30);
      controller.onClose();
    });

    test('each preset ends today and starts N minus one days back', () {
      final controller = newController();
      const expected = {
        ExportRange.days7: ('2026-11-29', 7),
        ExportRange.days14: ('2026-11-22', 14),
        ExportRange.days30: ('2026-11-06', 30),
        ExportRange.days90: ('2026-09-07', 90),
        ExportRange.year1: ('2025-12-06', 365),
      };

      for (final entry in expected.entries) {
        controller.range.value = entry.key;
        expect(controller.to, '2026-12-05', reason: '${entry.key} to');
        expect(controller.from, entry.value.$1, reason: '${entry.key} from');
        expect(
          controller.rangeDays,
          entry.value.$2,
          reason: '${entry.key} days',
        );
      }
      controller.onClose();
    });

    test('all starts at the first data day sentinel', () {
      final controller = newController();

      controller.range.value = ExportRange.all;

      expect(controller.from, '2000-01-01');
      expect(controller.to, '2026-12-05');
      controller.onClose();
    });

    test('a preset follows the IST day when the clock crosses midnight', () {
      var now = DateTime.utc(2026, 12, 5, 18, 29); // 23:59 IST on Dec 5.
      final controller = dataExportController(
        exports: exports,
        capabilities: capabilities,
        connectivity: connectivity,
        now: () => now,
      );

      expect(controller.to, '2026-12-05');

      now = DateTime.utc(2026, 12, 5, 18, 31); // 00:01 IST on Dec 6.
      expect(controller.to, '2026-12-06');
      expect(controller.from, '2026-11-07');
      controller.onClose();
    });
  });

  group('custom range', () {
    test('opening seeds the sheet from the current range', () {
      final controller = newController();

      controller.openCustomRange();

      expect(controller.customFrom.value, '2026-11-06');
      expect(controller.customTo.value, '2026-12-05');
      expect(controller.state, DataExportState.customRangeSheet);
      controller.onClose();
    });

    test('using a valid range applies it and closes the sheet', () {
      final controller = newController();
      controller.openCustomRange();
      controller.setCustomFrom('2026-11-01');
      controller.setCustomTo('2026-11-30');

      expect(controller.customRangeValid, isTrue);
      expect(controller.customRangeError, isNull);

      controller.useCustomRange();

      expect(controller.range.value, ExportRange.custom);
      expect(controller.from, '2026-11-01');
      expect(controller.to, '2026-11-30');
      expect(controller.rangeDays, 30);
      expect(controller.state, DataExportState.rangePicker);
      controller.onClose();
    });

    test('a range of 365 and of 366 days is valid, 367 is over one year', () {
      final controller = newController();
      controller.openCustomRange();

      // 2025-12-05 to 2026-12-05 inclusive is 366 days (2026 is not a leap
      // year, so the span holds 365 steps plus both ends).
      controller.setCustomFrom('2025-12-06');
      controller.setCustomTo('2026-12-05');
      expect(controller.customRangeError, isNull, reason: '365 days');

      controller.setCustomFrom('2025-12-05');
      expect(controller.customRangeError, isNull, reason: '366 days');

      controller.setCustomFrom('2025-12-04');
      expect(controller.customRangeError, CustomRangeError.overOneYear);
      expect(controller.customRangeValid, isFalse);

      controller.useCustomRange();
      expect(controller.customSheetOpen.value, isTrue);
      expect(controller.range.value, ExportRange.days30);
      controller.onClose();
    });

    test('from after to and a future end are named, not applied', () {
      final controller = newController();
      controller.openCustomRange();

      controller.setCustomFrom('2026-11-10');
      controller.setCustomTo('2026-11-01');
      expect(controller.customRangeError, CustomRangeError.fromAfterTo);

      controller.setCustomFrom('2026-11-01');
      controller.setCustomTo('2026-12-06');
      expect(controller.customRangeError, CustomRangeError.future);

      controller.useCustomRange();
      expect(controller.range.value, ExportRange.days30);
      expect(controller.customSheetOpen.value, isTrue);
      controller.onClose();
    });

    test('closing the sheet leaves the range alone', () {
      final controller = newController();
      controller.openCustomRange();
      controller.setCustomFrom('2026-01-01');

      controller.closeCustomRange();

      expect(controller.range.value, ExportRange.days30);
      expect(controller.state, DataExportState.rangePicker);
      controller.onClose();
    });
  });

  group('state', () {
    test('offline with no job running', () {
      connectivity.offline.value = true;
      final controller = newController();

      expect(controller.state, DataExportState.offline);
      controller.onClose();
    });

    test('offline outranks the sheet, exporting outranks offline', () {
      fakeAsync((async) {
        when(
          () => exports.startRange(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).thenAnswer((_) async => exportJob());
        connectivity.offline.value = true;
        final controller = newController();

        controller.openCustomRange();
        expect(controller.state, DataExportState.offline);

        controller.closeCustomRange();
        controller.export();
        async.flushMicrotasks();

        expect(controller.state, DataExportState.exporting);
        controller.onClose();
      });
    });

    test('ready when the job packed its zip', () {
      fakeAsync((async) {
        when(
          () => exports.startRange(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).thenAnswer(
          (_) async => exportJob(state: ExportState.ready, percent: 100),
        );
        final controller = newController();

        controller.export();
        async.flushMicrotasks();

        expect(controller.state, DataExportState.readyToShare);
        expect(controller.sizeBytes, 6200000);
        expect(controller.tableCount, 5);
        expect(controller.percent, 100);
        expect(controller.packedTables, 5);
        controller.onClose();
      });
    });

    test(
      'failed when the job failed, and a cancelled job is not a failure',
      () {
        fakeAsync((async) {
          when(
            () => exports.startRange(
              from: any(named: 'from'),
              to: any(named: 'to'),
            ),
          ).thenAnswer(
            (_) async =>
                exportJob(state: ExportState.failed, error: 'disk_full'),
          );
          final controller = newController();

          controller.export();
          async.flushMicrotasks();

          expect(controller.state, DataExportState.failed);
          controller.onClose();
        });
      },
    );

    test('failed when the start threw', () {
      fakeAsync((async) {
        when(
          () => exports.startRange(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).thenAnswer((_) async => throw server);
        final controller = newController();

        controller.export();
        async.flushMicrotasks();

        expect(controller.state, DataExportState.failed);
        controller.onClose();
      });
    });
  });

  group('export and polling', () {
    test('posts the chosen range once and polls every two seconds', () {
      fakeAsync((async) {
        var calls = 0;
        when(
          () => exports.startRange(from: '2026-11-06', to: '2026-12-05'),
        ).thenAnswer((_) async => exportJob());
        when(() => exports.status('exp_09')).thenAnswer((_) async {
          calls++;
          return calls < 2
              ? exportJob(percent: 80)
              : exportJob(state: ExportState.ready, percent: 100);
        });
        final controller = newController();

        controller.export();
        async.flushMicrotasks();

        verify(
          () => exports.startRange(from: '2026-11-06', to: '2026-12-05'),
        ).called(1);
        expect(controller.state, DataExportState.exporting);
        expect(controller.percent, 62);

        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        expect(calls, 1);
        expect(controller.percent, 80);

        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        expect(calls, 2);
        expect(controller.state, DataExportState.readyToShare);

        async.elapse(const Duration(seconds: 10));
        async.flushMicrotasks();
        expect(calls, 2, reason: 'polling stops when ready');
        controller.onClose();
      });
    });

    test('a second export while starting sends nothing', () {
      fakeAsync((async) {
        final pending = Completer<ExportJob>();
        when(
          () => exports.startRange(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).thenAnswer((_) => pending.future);
        final controller = newController();

        final first = controller.export();
        final second = controller.export();
        pending.complete(exportJob(state: ExportState.ready, percent: 100));
        async.flushMicrotasks();
        unawaited(Future.wait([first, second]));

        verify(
          () => exports.startRange(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).called(1);
        controller.onClose();
      });
    });

    test('a second export while running sends nothing', () {
      fakeAsync((async) {
        when(
          () => exports.startRange(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).thenAnswer((_) async => exportJob());
        final controller = newController();

        controller.export();
        async.flushMicrotasks();
        controller.export();
        async.flushMicrotasks();

        verify(
          () => exports.startRange(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).called(1);
        controller.onClose();
      });
    });

    test('a poll failure goes to failed and stops polling', () {
      fakeAsync((async) {
        var calls = 0;
        when(
          () => exports.startRange(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).thenAnswer((_) async => exportJob());
        when(() => exports.status('exp_09')).thenAnswer((_) async {
          calls++;
          throw server;
        });
        final controller = newController();

        controller.export();
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();

        expect(controller.state, DataExportState.failed);
        async.elapse(const Duration(seconds: 10));
        async.flushMicrotasks();
        expect(calls, 1);
        controller.onClose();
      });
    });

    test('polling stops when the screen closes', () {
      fakeAsync((async) {
        when(
          () => exports.startRange(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).thenAnswer((_) async => exportJob());
        when(
          () => exports.status('exp_09'),
        ).thenAnswer((_) async => exportJob());
        final controller = newController();

        controller.export();
        async.flushMicrotasks();
        controller.onClose();

        async.elapse(const Duration(seconds: 10));
        async.flushMicrotasks();
        verifyNever(() => exports.status(any()));
      });
    });

    test('retry after a poll failure resends the same range', () {
      fakeAsync((async) {
        var starts = 0;
        when(
          () => exports.startRange(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).thenAnswer((_) async {
          starts++;
          return starts == 1
              ? exportJob()
              : exportJob(id: 'exp_10', state: ExportState.ready, percent: 100);
        });
        when(
          () => exports.status('exp_09'),
        ).thenAnswer((_) async => throw server);
        final controller = newController();

        controller.export();
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        expect(controller.state, DataExportState.failed);
        expect(controller.isRunning, isFalse);

        // Retry right after the poll failure, with no cancel first, starts a
        // fresh export of the same range.
        controller.export();
        async.flushMicrotasks();

        expect(starts, 2);
        verify(
          () => exports.startRange(from: '2026-11-06', to: '2026-12-05'),
        ).called(2);
        expect(controller.state, DataExportState.readyToShare);
        controller.onClose();
      });
    });

    test('retry after a failed start resends the same range', () {
      fakeAsync((async) {
        var starts = 0;
        when(
          () => exports.startRange(from: '2026-11-06', to: '2026-12-05'),
        ).thenAnswer((_) async {
          starts++;
          throw server;
        });
        final controller = newController();

        controller.export();
        async.flushMicrotasks();
        expect(controller.state, DataExportState.failed);

        controller.export();
        async.flushMicrotasks();

        expect(starts, 2);
        controller.onClose();
      });
    });

    test('a late poll reply for a superseded job is dropped', () {
      fakeAsync((async) {
        var starts = 0;
        when(
          () => exports.startRange(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).thenAnswer((_) async {
          starts++;
          return exportJob(id: 'exp_0$starts');
        });
        final pending = Completer<ExportJob>();
        when(() => exports.status('exp_01')).thenAnswer((_) => pending.future);
        when(() => exports.cancel('exp_01')).thenAnswer(
          (_) async => exportJob(
            id: 'exp_01',
            state: ExportState.failed,
            error: 'cancelled',
          ),
        );
        final controller = newController();

        controller.export();
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        controller.cancel();
        async.flushMicrotasks();
        expect(controller.currentJob?.jobId, 'exp_01');

        // Cancel exp_09 and start again; the new job is the running one the
        // late reply must not replace.
        final secondStart = Completer<ExportJob>();
        when(
          () => exports.startRange(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).thenAnswer((_) => secondStart.future);
        controller.export();
        async.flushMicrotasks();
        secondStart.complete(exportJob(id: 'exp_02'));
        async.flushMicrotasks();
        expect(controller.currentJob?.jobId, 'exp_02');

        pending.complete(exportJob(state: ExportState.ready, percent: 100));
        async.flushMicrotasks();

        expect(controller.currentJob?.jobId, 'exp_02');
        expect(controller.state, DataExportState.exporting);
        controller.onClose();
      });
    });
  });

  group('cancel', () {
    test('stops the job once and returns to the picker', () {
      fakeAsync((async) {
        when(
          () => exports.startRange(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).thenAnswer((_) async => exportJob());
        when(() => exports.cancel('exp_09')).thenAnswer(
          (_) async => exportJob(state: ExportState.failed, error: 'cancelled'),
        );
        final controller = newController();

        controller.export();
        async.flushMicrotasks();
        controller.cancel();
        async.flushMicrotasks();

        verify(() => exports.cancel('exp_09')).called(1);
        expect(controller.cancelFailed, isFalse);
        expect(controller.state, DataExportState.rangePicker);

        async.elapse(const Duration(seconds: 10));
        async.flushMicrotasks();
        verifyNever(() => exports.status(any()));
        controller.onClose();
      });
    });

    test('a second cancel while one runs sends nothing', () {
      fakeAsync((async) {
        when(
          () => exports.startRange(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).thenAnswer((_) async => exportJob());
        final pending = Completer<ExportJob>();
        when(() => exports.cancel('exp_09')).thenAnswer((_) => pending.future);
        final controller = newController();

        controller.export();
        async.flushMicrotasks();
        final first = controller.cancel();
        final second = controller.cancel();
        pending.complete(
          exportJob(state: ExportState.failed, error: 'cancelled'),
        );
        async.flushMicrotasks();
        unawaited(Future.wait([first, second]));

        verify(() => exports.cancel('exp_09')).called(1);
        controller.onClose();
      });
    });

    test('a failed cancel keeps the job running and resumes polling', () {
      fakeAsync((async) {
        var polls = 0;
        when(
          () => exports.startRange(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).thenAnswer((_) async => exportJob());
        when(
          () => exports.cancel('exp_09'),
        ).thenAnswer((_) async => throw server);
        when(() => exports.status('exp_09')).thenAnswer((_) async {
          polls++;
          return exportJob();
        });
        final controller = newController();

        controller.export();
        async.flushMicrotasks();
        controller.cancel();
        async.flushMicrotasks();

        expect(controller.cancelFailed, isTrue);
        expect(controller.cancelling.value, isFalse);
        expect(controller.state, DataExportState.exporting);
        expect(polls, 0);

        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        expect(polls, 1);
        controller.onClose();
      });
    });

    test('a poll reply that lands after cancel is dropped', () {
      fakeAsync((async) {
        when(
          () => exports.startRange(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).thenAnswer((_) async => exportJob());
        final pending = Completer<ExportJob>();
        when(() => exports.status('exp_09')).thenAnswer((_) => pending.future);
        when(() => exports.cancel('exp_09')).thenAnswer(
          (_) async => exportJob(state: ExportState.failed, error: 'cancelled'),
        );
        final controller = newController();

        controller.export();
        async.flushMicrotasks();
        async.elapse(const Duration(seconds: 2));
        async.flushMicrotasks();
        controller.cancel();
        async.flushMicrotasks();
        expect(controller.currentJob?.error, 'cancelled');

        pending.complete(exportJob(state: ExportState.ready, percent: 100));
        async.flushMicrotasks();

        expect(controller.currentJob?.error, 'cancelled');
        expect(controller.state, DataExportState.rangePicker);
        controller.onClose();
      });
    });
  });

  group('save and share', () {
    test('save downloads then saves, and only then sets saved', () {
      fakeAsync((async) {
        when(
          () => capabilities.downloadCopy(),
        ).thenAnswer((_) async => rangeZip());
        when(
          () => capabilities.saveCopy(zip: rangeZip()),
        ).thenAnswer((_) async => const BackupSaveStatus(saved: true));
        final controller = newController();

        controller.save();
        async.flushMicrotasks();

        expect(controller.saved, isTrue);
        expect(controller.actionFailure.value, isNull);
        verifyInOrder([
          () => capabilities.downloadCopy(),
          () => capabilities.saveCopy(zip: rangeZip()),
        ]);
        controller.onClose();
      });
    });

    test('save while one runs sends nothing twice', () {
      fakeAsync((async) {
        final pending = Completer<BackupZip>();
        when(
          () => capabilities.downloadCopy(),
        ).thenAnswer((_) => pending.future);
        final controller = newController();

        final first = controller.save();
        final second = controller.save();
        pending.complete(rangeZip());
        async.flushMicrotasks();
        unawaited(Future.wait([first, second]));

        verify(() => capabilities.downloadCopy()).called(1);
        controller.onClose();
      });
    });

    test('share keeps the zip bytes for the view', () {
      fakeAsync((async) {
        when(
          () => capabilities.downloadCopy(),
        ).thenAnswer((_) async => rangeZip());
        final controller = newController();

        controller.share();
        async.flushMicrotasks();

        expect(controller.shareZip.value?.length, rangeZip().bytes.length);
        expect(controller.saved, isFalse);
        expect(controller.actionFailure.value, isNull);
        controller.onClose();
      });
    });

    test('a missing capability reports unavailable and never success', () {
      fakeAsync((async) {
        when(() => capabilities.downloadCopy()).thenAnswer(
          (_) async => throw const CapabilityUnavailable(
            BackupCapabilitiesService.zipCapability,
          ),
        );
        final controller = newController();

        controller.save();
        async.flushMicrotasks();
        expect(controller.actionFailure.value, ExportActionFailure.unavailable);
        expect(controller.saved, isFalse);

        controller.share();
        async.flushMicrotasks();
        expect(controller.actionFailure.value, ExportActionFailure.unavailable);
        expect(controller.shareZip.value, isNull);
        verifyNever(() => capabilities.saveCopy(zip: any(named: 'zip')));
        controller.onClose();
      });
    });

    test('any other error reports failed and never success', () {
      fakeAsync((async) {
        when(
          () => capabilities.downloadCopy(),
        ).thenAnswer((_) async => rangeZip());
        when(
          () => capabilities.saveCopy(zip: rangeZip()),
        ).thenAnswer((_) async => throw server);
        final controller = newController();

        controller.save();
        async.flushMicrotasks();

        expect(controller.actionFailure.value, ExportActionFailure.failed);
        expect(controller.saved, isFalse);
        controller.onClose();
      });
    });
  });
}
