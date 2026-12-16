import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/strap_upload_queue.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';
import 'package:heliolytics/app/data/services/sync/pending_upload.dart';
import 'package:heliolytics/app/data/services/sync/strap_upload_queue_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/upload_queue/controllers/upload_queue_controller.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockSyncOrchestrator extends Mock
    with _ServiceLifecycle
    implements SyncOrchestratorService {}

class MockStrapUploadQueueService extends Mock
    with _ServiceLifecycle
    implements StrapUploadQueueService {}

/// The three nights OpenPencil draws, newest first, 5.3 MB in all.
const List<UploadQueueNight> openPencilNights = [
  UploadQueueNight(
    date: '2026-11-29',
    kinds: ['sleep', 'hr', 'steps'],
    bytes: 1800000,
  ),
  UploadQueueNight(
    date: '2026-11-28',
    kinds: ['sleep', 'hr', 'steps'],
    bytes: 2100000,
  ),
  UploadQueueNight(
    date: '2026-11-27',
    kinds: ['sleep', 'hr', 'steps'],
    bytes: 1400000,
  ),
];

/// The last seven nights ending Monday 30 November, all on the server.
const List<UploadQueueDay> openPencilWeek = [
  UploadQueueDay(date: '2026-11-24', sent: true),
  UploadQueueDay(date: '2026-11-25', sent: true),
  UploadQueueDay(date: '2026-11-26', sent: true),
  UploadQueueDay(date: '2026-11-27', sent: true),
  UploadQueueDay(date: '2026-11-28', sent: true),
  UploadQueueDay(date: '2026-11-29', sent: true),
  UploadQueueDay(date: '2026-11-30', sent: true),
];

StrapUploadQueue openPencilQueue({
  bool wifiOnly = true,
  bool uploadAfterSync = true,
  UploadConnection connection = UploadConnection.wifi,
  List<UploadQueueNight> nights = openPencilNights,
}) => StrapUploadQueue(
  nights: nights,
  lastNights: openPencilWeek,
  wifiOnly: wifiOnly,
  uploadAfterSync: uploadAfterSync,
  connection: connection,
);

/// 5.3 MB waiting, nothing confirmed yet.
const PendingUploadSummary waiting = PendingUploadSummary(
  parts: 1,
  bytes: 5300000,
  totalBytes: 5300000,
);

/// The send is 3.4 MB across (64 per cent of 5.3 MB).
const PendingUploadSummary sending = PendingUploadSummary(
  parts: 1,
  bytes: 1900000,
  sentBytes: 3400000,
  totalBytes: 5300000,
);

const SyncRunSnapshot uploadingRun = SyncRunSnapshot(
  phase: SyncPhase.uploading,
  progressPct: 93,
);

const SyncRunSnapshot failedRun = SyncRunSnapshot(
  outcome: SyncFailed(
    'Upload failed. Retry the upload.',
    hasPendingUpload: true,
    canRetryUpload: true,
  ),
);

/// A mocked sync service and queue service with live values, a real
/// [ConnectivityState] and the controller under test.
class UploadQueueFixture {
  UploadQueueFixture({
    PendingUploadSummary summary = PendingUploadSummary.none,
    SyncRunSnapshot run = const SyncRunSnapshot(),
    StrapUploadQueue? queue,
    this.fixturesAvailable = true,
  }) : summaryRx = Rx<PendingUploadSummary>(summary),
       runRx = Rx<SyncRunSnapshot>(run),
       queueValue = queue ?? openPencilQueue() {
    when(() => sync.pendingSummary).thenReturn(summaryRx);
    when(() => sync.run).thenReturn(runRx);
    when(() => sync.kinds).thenReturn(kindsRx);
    when(() => sync.restorePending()).thenAnswer((_) async {
      final gate = restoreGate;
      if (gate != null) await gate.future;
    });
    when(() => sync.retryLastUpload()).thenAnswer((_) async {
      retries++;
      final gate = retryGate;
      if (gate != null) await gate.future;
      return retryOutcome();
    });
    when(() => queueService.fetch()).thenAnswer((_) async {
      fetches++;
      final gate = fetchGate;
      final value = queueValue;
      if (gate != null) await gate.future;
      if (!fixturesAvailable) {
        throw const CapabilityUnavailable(StrapUploadQueueService.capability);
      }
      if (fetchError != null) throw fetchError!;
      return value;
    });
    when(() => queueService.setWifiOnly(any())).thenAnswer((invocation) async {
      writes++;
      final gate = writeGate;
      if (gate != null) await gate.future;
      if (writeError != null) throw writeError!;
      queueValue = queueValue.copyWith(
        wifiOnly: invocation.positionalArguments.first as bool,
      );
      return queueValue;
    });
    when(() => queueService.setUploadAfterSync(any())).thenAnswer((
      invocation,
    ) async {
      writes++;
      final gate = writeGate;
      if (gate != null) await gate.future;
      if (writeError != null) throw writeError!;
      queueValue = queueValue.copyWith(
        uploadAfterSync: invocation.positionalArguments.first as bool,
      );
      return queueValue;
    });
  }

  final MockSyncOrchestrator sync = MockSyncOrchestrator();
  final MockStrapUploadQueueService queueService =
      MockStrapUploadQueueService();
  final ConnectivityState connectivity = ConnectivityState();
  final Rx<PendingUploadSummary> summaryRx;
  final Rx<SyncRunSnapshot> runRx;
  final Rx<SyncKindsSnapshot> kindsRx = Rx(SyncKindsSnapshot.initial());

  StrapUploadQueue queueValue;
  bool fixturesAvailable;

  int retries = 0;
  int fetches = 0;
  int writes = 0;
  Object? writeError;
  Object? fetchError;
  Completer<void>? restoreGate;
  Completer<void>? fetchGate;
  Completer<void>? retryGate;
  Completer<void>? writeGate;

  /// What the retry answers; by default it lands and empties the queue.
  SyncRunOutcome Function() retryOutcome = () => const SyncAccepted();

  /// Makes the retry empty the queue, as the sync service does on accept.
  void emptyOnRetry() {
    retryOutcome = () {
      summaryRx.value = PendingUploadSummary.none;
      runRx.value = const SyncRunSnapshot(outcome: SyncAccepted());
      return const SyncAccepted();
    };
  }

  UploadQueueController put() {
    final controller = UploadQueueController(
      sync: sync,
      queue: queueService,
      connectivity: connectivity,
    );
    Get.put(controller);
    return controller;
  }

  /// Puts the controller and waits for its first read.
  Future<UploadQueueController> putLoaded() async {
    final controller = put();
    await controller.load();
    return controller;
  }
}
