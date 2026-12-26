import 'dart:async';

import 'package:get/get.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/services/sync/pending_upload.dart';
import 'package:heliolytics/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/upload_queue/controllers/upload_queue_controller.dart';

import '../../../support/getx_test_helpers.dart';
import '../upload_queue_test_support.dart';

void main() {
  tearDown(resetGetx);

  group('state', () {
    test('loading while the first read runs', () async {
      final fixture = UploadQueueFixture(summary: waiting)
        ..restoreGate = Completer<void>();
      final controller = fixture.put();
      await Future<void>.delayed(Duration.zero);

      expect(controller.status.value, LoadStatus.loading);
      expect(controller.state, UploadQueueState.loading);
      expect(controller.heroDots, everyElement(UploadHeroDot.empty));

      fixture.restoreGate!.complete();
      await Future<void>.delayed(Duration.zero);

      expect(controller.state, UploadQueueState.threeWaiting);
    });

    test('empty when nothing waits', () async {
      final controller = await UploadQueueFixture().putLoaded();

      expect(controller.state, UploadQueueState.empty);
      expect(controller.nightsLeft, 0);
      expect(controller.rows, isEmpty);
      expect(controller.heroDots, List.filled(3, UploadHeroDot.empty));
      expect(controller.wifiOnly, isTrue);
      expect(controller.uploadAfterSync, isTrue);
    });

    test(
      'three waiting when an upload waits and nothing else applies',
      () async {
        final controller = await UploadQueueFixture(
          summary: waiting,
        ).putLoaded();

        expect(controller.state, UploadQueueState.threeWaiting);
        expect(controller.pendingParts, 3);
        expect(controller.nightsLeft, 3);
        expect(controller.waitingBytes, 5300000);
        expect(controller.oldestNightDate, '2026-11-27');
        expect(controller.failedCount, 0);
        expect(controller.heroDots, List.filled(3, UploadHeroDot.waiting));
        expect(controller.rows.map((row) => row.dayKey), [
          '2026-11-27',
          '2026-11-28',
          '2026-11-29',
        ]);
        expect(controller.rows.map((row) => row.bytes), [
          1400000,
          2100000,
          1800000,
        ]);
        expect(
          controller.rows.map((row) => row.status),
          everyElement(UploadNightStatus.waiting),
        );
      },
    );

    test('rows are the saved parts and nothing else', () async {
      final fixture = UploadQueueFixture();
      final controller = await fixture.putLoaded();
      expect(controller.rows, isEmpty);

      // 01:30 IST on 18 December is still 17 December in UTC.
      fixture.summaryRx.value = PendingUploadSummary(
        parts: 2,
        items: [
          PendingPartSummary(
            bytes: 100000,
            savedAt: DateTime.utc(2026, 12, 17, 20),
          ),
          const PendingPartSummary(bytes: 250000),
        ],
        bytes: 350000,
        totalBytes: 350000,
        oldestAt: DateTime.utc(2026, 12, 17, 20),
      );

      expect(controller.rows.map((row) => row.dayKey), ['2026-12-18', null]);
      expect(controller.rows.map((row) => row.bytes), [100000, 250000]);
      expect(controller.oldestNightDate, '2026-12-18');
    });

    test('uploading marks the first waiting part as sending', () async {
      final controller = await UploadQueueFixture(
        summary: sending,
        run: uploadingRun,
      ).putLoaded();

      expect(controller.state, UploadQueueState.uploading);
      expect(controller.sentBytes, 3400000);
      expect(controller.totalBytes, 5300000);
      expect(controller.rows.map((row) => row.dayKey), [
        '2026-11-28',
        '2026-11-29',
      ]);
      expect(controller.rows.map((row) => row.status), [
        UploadNightStatus.sending,
        UploadNightStatus.waiting,
      ]);
      expect(controller.nightsLeft, 2);
      expect(controller.heroDots, [
        UploadHeroDot.sent,
        UploadHeroDot.active,
        UploadHeroDot.waiting,
      ]);
    });

    test('failed when the last send stopped with the upload held', () async {
      final controller = await UploadQueueFixture(
        summary: waiting,
        run: failedRun,
      ).putLoaded();

      expect(controller.state, UploadQueueState.failed);
      expect(controller.failedCount, 1);
      expect(controller.nightsLeft, 3);
      expect(
        controller.rows.map((row) => row.status),
        everyElement(UploadNightStatus.waiting),
      );
    });

    test('only a refusal by the server reads as cloud rejected', () async {
      final refused = await UploadQueueFixture(
        summary: waiting,
        run: failedRun,
      ).putLoaded();
      expect(refused.sendError, isNull);
      Get.reset();

      final unreached = await UploadQueueFixture(
        summary: waiting,
        run: const SyncRunSnapshot(
          outcome: SyncFailed(
            'Request timed out. Check your connection.',
            hasPendingUpload: true,
          ),
        ),
      ).putLoaded();
      expect(unreached.sendError, 'Request timed out. Check your connection.');
    });

    test('an upload the server needs more time for did not fail', () async {
      final controller = await UploadQueueFixture(
        summary: waiting,
        run: const SyncRunSnapshot(
          outcome: SyncFailed(
            'more time',
            hasPendingUpload: true,
            serverNeedsTime: true,
          ),
        ),
      ).putLoaded();

      expect(controller.state, UploadQueueState.threeWaiting);
      expect(controller.failedCount, 0);
    });

    test('an upload held by the upload choices did not fail', () async {
      final controller = await UploadQueueFixture(
        summary: waiting,
        run: const SyncRunSnapshot(
          outcome: SyncFailed(
            'Sync after upload is off',
            held: true,
            hasPendingUpload: true,
          ),
        ),
      ).putLoaded();

      expect(controller.state, UploadQueueState.threeWaiting);
      expect(controller.failedCount, 0);
    });
    test('a failure with nothing held is not the failed state', () async {
      final controller = await UploadQueueFixture(run: failedRun).putLoaded();

      expect(controller.state, UploadQueueState.empty);
      expect(controller.failedCount, 0);
    });

    test('a run that is open is not the failed state', () async {
      final fixture = UploadQueueFixture(summary: waiting, run: failedRun);
      final controller = await fixture.putLoaded();
      fixture.runRx.value = const SyncRunSnapshot(phase: SyncPhase.fetching);

      expect(controller.state, UploadQueueState.threeWaiting);
    });

    test('offline when an upload waits and the phone is offline', () async {
      final fixture = UploadQueueFixture(summary: waiting);
      final controller = await fixture.putLoaded();
      fixture.connectivity.markSavedCopy(DateTime.utc(2026, 11, 30));

      expect(controller.state, UploadQueueState.offline);
      expect(controller.waitingBytes, 5300000);
      expect(controller.rows, hasLength(3));
    });

    test('offline wins over a failed send', () async {
      final fixture = UploadQueueFixture(summary: waiting, run: failedRun);
      final controller = await fixture.putLoaded();
      fixture.connectivity.markSavedCopy(DateTime.utc(2026, 11, 30));

      expect(controller.state, UploadQueueState.offline);
    });

    test('offline with nothing waiting is empty', () async {
      final fixture = UploadQueueFixture();
      final controller = await fixture.putLoaded();
      fixture.connectivity.markSavedCopy(DateTime.utc(2026, 11, 30));

      expect(controller.state, UploadQueueState.empty);
    });

    test('a send that is running wins over offline', () async {
      final fixture = UploadQueueFixture(summary: sending, run: uploadingRun);
      final controller = await fixture.putLoaded();
      fixture.connectivity.markSavedCopy(DateTime.utc(2026, 11, 30));

      expect(controller.state, UploadQueueState.uploading);
    });

    test(
      'Wi-Fi only when the choice is on and the phone is on mobile data',
      () async {
        final controller = await UploadQueueFixture(
          summary: waiting,
          connection: ConnectivityResult.mobile,
        ).putLoaded();

        expect(controller.state, UploadQueueState.wifiOnly);
        expect(controller.waitingBytes, 5300000);
      },
    );

    test('the page follows the connection when it changes', () async {
      final fixture = UploadQueueFixture(summary: waiting);
      final controller = await fixture.putLoaded();
      expect(controller.state, UploadQueueState.threeWaiting);

      fixture.connectionChanges.add([ConnectivityResult.mobile]);
      await pumpEventQueue();
      expect(controller.state, UploadQueueState.wifiOnly);

      fixture.connectionChanges.add([ConnectivityResult.wifi]);
      await pumpEventQueue();
      expect(controller.state, UploadQueueState.threeWaiting);
    });

    test('mobile data alongside Wi-Fi is not held', () async {
      final fixture = UploadQueueFixture(summary: waiting);
      final controller = await fixture.putLoaded();

      fixture.connectionChanges.add([
        ConnectivityResult.mobile,
        ConnectivityResult.wifi,
      ]);
      await pumpEventQueue();

      expect(controller.state, UploadQueueState.threeWaiting);
    });

    test('mobile data with Wi-Fi only off is three waiting', () async {
      final controller = await UploadQueueFixture(
        summary: waiting,
        wifiOnly: false,
        connection: ConnectivityResult.mobile,
      ).putLoaded();

      expect(controller.state, UploadQueueState.threeWaiting);
    });

    test('Wi-Fi only wins over a failed send', () async {
      final controller = await UploadQueueFixture(
        summary: waiting,
        run: failedRun,
        connection: ConnectivityResult.mobile,
      ).putLoaded();

      expect(controller.state, UploadQueueState.wifiOnly);
    });

    test('sent after an upload started here lands', () async {
      final fixture = UploadQueueFixture(summary: waiting)..emptyOnRetry();
      final controller = await fixture.putLoaded();

      await controller.uploadNow();

      expect(controller.state, UploadQueueState.sent);
      expect(controller.sentNights.value, 3);
      expect(controller.heroDots, List.filled(3, UploadHeroDot.sent));
      expect(controller.nightsLeft, 0);

      controller.dismissSent();

      expect(controller.state, UploadQueueState.empty);
    });

    test('blocked only is the blocked state, never empty or sent', () async {
      final controller = await UploadQueueFixture(
        summary: blockedOnly,
      ).putLoaded();

      expect(controller.state, UploadQueueState.blocked);
      expect(controller.hasPending, isFalse);
      expect(controller.hasBlocked, isTrue);
      expect(controller.blockedParts, 1);
      expect(controller.blockedBytes, 44236);
      expect(controller.blockedCode, sessionConflictCode);
      expect(controller.rows, isEmpty);
      expect(controller.heroDots, [UploadHeroDot.empty]);
      expect(controller.wifiOnly, isTrue);
      expect(controller.uploadAfterSync, isTrue);
    });

    test('blocked only after a restart is read from the restore', () async {
      final fixture = UploadQueueFixture()..restoreGate = Completer<void>();
      final controller = fixture.put();
      await Future<void>.delayed(Duration.zero);
      expect(controller.state, UploadQueueState.loading);

      fixture.summaryRx.value = blockedOnly;
      fixture.restoreGate!.complete();
      await Future<void>.delayed(Duration.zero);

      expect(controller.state, UploadQueueState.blocked);
      expect(controller.blockedBytes, 44236);
    });

    test('blocked beside waiting keeps the waiting state', () async {
      final controller = await UploadQueueFixture(
        summary: waitingAndBlocked,
      ).putLoaded();

      expect(controller.state, UploadQueueState.threeWaiting);
      expect(controller.pendingParts, 3);
      expect(controller.hasBlocked, isTrue);
      expect(controller.blockedBytes, 44236);
      expect(controller.waitingBytes, 5300000);
    });

    test('blocked beside waiting keeps the offline state', () async {
      final fixture = UploadQueueFixture(summary: waitingAndBlocked);
      fixture.connectivity.markSavedCopy(DateTime.utc(2026, 11, 30));
      final controller = await fixture.putLoaded();

      expect(controller.state, UploadQueueState.offline);
      expect(controller.hasBlocked, isTrue);
    });

    test('blocked beside waiting keeps the Wi-Fi only state', () async {
      final controller = await UploadQueueFixture(
        summary: waitingAndBlocked,
        connection: ConnectivityResult.mobile,
      ).putLoaded();

      expect(controller.state, UploadQueueState.wifiOnly);
      expect(controller.hasBlocked, isTrue);
    });

    test('nothing blocked and nothing waiting is empty', () async {
      final controller = await UploadQueueFixture().putLoaded();

      expect(controller.hasBlocked, isFalse);
      expect(controller.state, UploadQueueState.empty);
    });

    test('the others sent leave the block, not a caught up page', () async {
      final fixture = UploadQueueFixture(summary: waitingAndBlocked);
      final controller = await fixture.putLoaded();
      fixture.retryOutcome = () {
        fixture.summaryRx.value = blockedOnly;
        return const SyncAccepted();
      };

      await controller.uploadNow();

      expect(controller.state, UploadQueueState.blocked);
      expect(controller.sentNights.value, 3);
      expect(controller.blockedBytes, 44236);
    });

    test('a send that ends on a block counts the parts ahead of it', () async {
      final fixture = UploadQueueFixture(summary: waiting);
      final controller = await fixture.putLoaded();
      fixture.retryOutcome = () {
        // Two parts were sent, the last was blocked.
        fixture.summaryRx.value = blockedOnly;
        return const SyncFailed(
          'The cloud already holds a different upload.',
          blockedCode: sessionConflictCode,
        );
      };

      await controller.uploadNow();

      expect(controller.state, UploadQueueState.blocked);
      expect(controller.sentNights.value, 2);
    });

    test('a block that sent nothing is not an upload', () async {
      final fixture = UploadQueueFixture(
        summary: const PendingUploadSummary(
          parts: 1,
          items: [PendingPartSummary(bytes: 44236)],
          bytes: 44236,
          totalBytes: 44236,
        ),
      );
      final controller = await fixture.putLoaded();
      fixture.retryOutcome = () {
        fixture.summaryRx.value = const PendingUploadSummary(
          blockedParts: 1,
          blockedBytes: 44236,
          blockedCode: destinationChangedCode,
        );
        return const SyncFailed(
          'Prepared for another account.',
          blockedCode: destinationChangedCode,
        );
      };

      await controller.uploadNow();

      expect(controller.state, UploadQueueState.blocked);
      expect(controller.sentNights.value, isNull);
    });

    test('Upload now with only blocked uploads sends nothing', () async {
      final fixture = UploadQueueFixture(summary: blockedOnly);
      final controller = await fixture.putLoaded();

      await controller.uploadNow();
      await controller.uploadOnMobileData();

      expect(fixture.retries, 0);
      expect(controller.state, UploadQueueState.blocked);
    });

    test('values follow the pending upload summary', () async {
      final summary = PendingUploadSummary(
        parts: 4,
        bytes: 2345678,
        totalBytes: 2345678,
        oldestAt: DateTime.utc(2026, 11, 26, 6, 30),
      );
      final controller = await UploadQueueFixture(summary: summary).putLoaded();

      expect(controller.pendingParts, 4);
      expect(controller.nightsLeft, 4);
      expect(controller.waitingBytes, 2345678);
      expect(controller.oldestNightDate, '2026-11-26');
      expect(controller.heroDots, List.filled(3, UploadHeroDot.waiting));
    });

    test('the page follows the sync service as the send moves', () async {
      final fixture = UploadQueueFixture(summary: waiting);
      final controller = await fixture.putLoaded();
      expect(controller.state, UploadQueueState.threeWaiting);

      fixture.runRx.value = uploadingRun;
      fixture.summaryRx.value = sending;
      expect(controller.state, UploadQueueState.uploading);

      fixture.summaryRx.value = PendingUploadSummary.none;
      fixture.runRx.value = const SyncRunSnapshot();
      expect(controller.state, UploadQueueState.empty);
    });
  });

  group('almost there', () {
    Future<UploadQueueController> at(int sent) => UploadQueueFixture(
      summary: PendingUploadSummary(
        parts: 1,
        bytes: 1000000 - sent,
        sentBytes: sent,
        totalBytes: 1000000,
      ),
      run: uploadingRun,
    ).putLoaded();

    test('59 per cent is not yet', () async {
      expect((await at(590000)).almostThere, isFalse);
    });

    test('60 per cent is', () async {
      final controller = await at(600000);

      expect(controller.sentShare, 0.6);
      expect(controller.almostThere, isTrue);
    });

    test('not while nothing is uploading', () async {
      final controller = await UploadQueueFixture(
        summary: const PendingUploadSummary(
          parts: 1,
          bytes: 100,
          sentBytes: 900,
          totalBytes: 1000,
        ),
      ).putLoaded();

      expect(controller.almostThere, isFalse);
    });
  });

  group('last sent', () {
    test('is the newest time the server confirmed a kind', () async {
      final fixture = UploadQueueFixture();
      final controller = await fixture.putLoaded();
      expect(controller.lastSentAt, isNull);

      final early = DateTime.utc(2026, 11, 30, 1);
      final late = DateTime.utc(2026, 11, 30, 2, 14);
      fixture.kindsRx.value = SyncKindsSnapshot([
        SyncKindEntry(
          kind: SyncKind.sleep,
          status: SyncKindStatus.done,
          lastGoodAt: early,
        ),
        SyncKindEntry(
          kind: SyncKind.stress,
          status: SyncKindStatus.done,
          lastGoodAt: late,
        ),
        const SyncKindEntry(kind: SyncKind.restingHr),
      ], hasRun: true);

      expect(controller.lastSentAt, late);
    });
  });

  group('load', () {
    test('reads only: it never sends', () async {
      final fixture = UploadQueueFixture(summary: waiting);
      fixture.put();
      await pumpEventQueue();

      verify(() => fixture.sync.restorePending()).called(1);
      verifyNever(
        () => fixture.sync.retryLastUpload(
          useMobileDataOnce: any(named: 'useMobileDataOnce'),
        ),
      );
    });
  });

  group('upload now', () {
    test('sends through the retry once and keeps the nights it sent', () async {
      final fixture = UploadQueueFixture(summary: waiting)..emptyOnRetry();
      final controller = await fixture.putLoaded();

      await controller.uploadNow();

      expect(fixture.retries, 1);
      expect(controller.sending.value, isFalse);
      expect(controller.sentNights.value, 3);
    });

    test('a second tap while one runs returns the open one', () async {
      final fixture = UploadQueueFixture(summary: waiting)
        ..emptyOnRetry()
        ..retryGate = Completer<void>();
      final controller = await fixture.putLoaded();

      final first = controller.uploadNow();
      final second = controller.uploadNow();
      await Future<void>.delayed(Duration.zero);

      expect(identical(first, second), isTrue);
      expect(controller.sending.value, isTrue);
      expect(fixture.retries, 1);

      fixture.retryGate!.complete();
      await first;

      expect(fixture.retries, 1);
      expect(controller.sending.value, isFalse);
    });

    test('a failed send keeps the upload and the page says failed', () async {
      final fixture = UploadQueueFixture(summary: waiting);
      fixture.retryOutcome = () {
        fixture.runRx.value = failedRun;
        return failedRun.outcome!;
      };
      final controller = await fixture.putLoaded();

      await controller.uploadNow();

      expect(controller.sentNights.value, isNull);
      expect(controller.hasPending, isTrue);
      expect(controller.state, UploadQueueState.failed);
      expect(controller.sending.value, isFalse);
    });

    test('a failed send can be sent again with the same call', () async {
      final fixture = UploadQueueFixture(summary: waiting, run: failedRun);
      final controller = await fixture.putLoaded();
      fixture.retryOutcome = () => failedRun.outcome!;
      await controller.uploadNow();

      fixture.emptyOnRetry();
      await controller.uploadNow();

      expect(fixture.retries, 2);
      expect(controller.state, UploadQueueState.sent);
    });

    test('a retry that throws is logged and releases the button', () async {
      final fixture = UploadQueueFixture(summary: waiting);
      fixture.retryOutcome = () => throw StateError('boom');
      final controller = await fixture.putLoaded();

      await controller.uploadNow();

      expect(controller.sending.value, isFalse);
      expect(controller.sentNights.value, isNull);
      expect(controller.refusal.value, isNotNull);
      expect(controller.state, UploadQueueState.threeWaiting);
    });

    test('a refusal goes once the run it waited for ends', () async {
      final fixture = UploadQueueFixture(summary: waiting);
      fixture.runRx.value = const SyncRunSnapshot(phase: SyncPhase.fetching);
      fixture.retryOutcome = () => const SyncFailed('Wait for the sync.');
      final controller = await fixture.putLoaded();

      await controller.uploadNow();
      expect(controller.refusal.value, 'Wait for the sync.');

      fixture.runRx.value = uploadingRun;
      await pumpEventQueue();
      expect(controller.refusal.value, 'Wait for the sync.');

      fixture.runRx.value = const SyncRunSnapshot(outcome: SyncAccepted());
      await pumpEventQueue();
      expect(controller.refusal.value, isNull);
    });

    test('nothing waiting sends nothing', () async {
      final fixture = UploadQueueFixture();
      final controller = await fixture.putLoaded();

      await controller.uploadNow();

      expect(fixture.retries, 0);
    });
  });

  group('Wi-Fi only on mobile data', () {
    test('Upload now sends nothing while the upload is held', () async {
      final fixture = UploadQueueFixture(
        summary: waiting,
        connection: ConnectivityResult.mobile,
      );
      final controller = await fixture.putLoaded();

      await controller.uploadNow();

      expect(fixture.retries, 0);
      expect(controller.state, UploadQueueState.wifiOnly);
    });

    test('Use mobile data once sends once and keeps Wi-Fi only on', () async {
      final fixture = UploadQueueFixture(
        summary: waiting,
        connection: ConnectivityResult.mobile,
      )..emptyOnRetry();
      final controller = await fixture.putLoaded();

      await controller.uploadOnMobileData();

      expect(fixture.onceRetries, 1);
      expect(controller.state, UploadQueueState.sent);
      expect(controller.wifiOnly, isTrue);
    });

    test('Upload now on Wi-Fi sends without the mobile data choice', () async {
      final fixture = UploadQueueFixture(summary: waiting)..emptyOnRetry();
      final controller = await fixture.putLoaded();

      await controller.uploadNow();

      expect(fixture.retries, 1);
      expect(fixture.onceRetries, 0);
    });
  });

  group('preferences', () {
    test('Wi-Fi only is kept and read back', () async {
      final fixture = UploadQueueFixture();
      final controller = await fixture.putLoaded();

      final done = await controller.setWifiOnly(false);

      expect(done, isTrue);
      expect(controller.wifiOnly, isFalse);
      expect(controller.uploadAfterSync, isTrue);
    });

    test('upload after sync is kept and read back', () async {
      final fixture = UploadQueueFixture();
      final controller = await fixture.putLoaded();

      final done = await controller.setUploadAfterSync(false);

      expect(done, isTrue);
      expect(controller.uploadAfterSync, isFalse);
      expect(controller.wifiOnly, isTrue);
    });

    test(
      'turning Wi-Fi only off releases a held upload to Upload now',
      () async {
        final fixture = UploadQueueFixture(
          summary: waiting,
          connection: ConnectivityResult.mobile,
        );
        final controller = await fixture.putLoaded();
        expect(controller.state, UploadQueueState.wifiOnly);

        await controller.setWifiOnly(false);

        expect(controller.state, UploadQueueState.threeWaiting);
      },
    );
  });
}
