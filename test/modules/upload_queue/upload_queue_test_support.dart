import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/storage/upload_preferences_storage.dart';
import 'package:heliolytics/data/services/sync/pending_upload.dart';
import 'package:heliolytics/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/data/services/sync/upload_network_gate.dart';
import 'package:heliolytics/modules/upload_queue/controllers/upload_queue_controller.dart';

import '../../support/memory_settings.dart';
import '../../support/test_server.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockSyncOrchestrator extends Mock
    with _ServiceLifecycle
    implements SyncOrchestratorService {}

/// Three parts waiting, 5.3 MB in all, in send order: frozen on Fri 27, Sat 28
/// and Sun 29 November (IST).
final PendingUploadSummary waiting = PendingUploadSummary(
  parts: 3,
  items: [
    PendingPartSummary(
      bytes: 1400000,
      savedAt: DateTime.utc(2026, 11, 27, 6, 30),
    ),
    PendingPartSummary(
      bytes: 2100000,
      savedAt: DateTime.utc(2026, 11, 28, 6, 30),
    ),
    PendingPartSummary(
      bytes: 1800000,
      savedAt: DateTime.utc(2026, 11, 29, 6, 30),
    ),
  ],
  bytes: 5300000,
  totalBytes: 5300000,
  oldestAt: DateTime.utc(2026, 11, 27, 6, 30),
);

/// The send is 3.4 MB across (64 per cent of 5.3 MB), two parts still waiting.
final PendingUploadSummary sending = PendingUploadSummary(
  parts: 2,
  items: [
    PendingPartSummary(
      bytes: 1100000,
      savedAt: DateTime.utc(2026, 11, 28, 6, 30),
    ),
    PendingPartSummary(
      bytes: 800000,
      savedAt: DateTime.utc(2026, 11, 29, 6, 30),
    ),
  ],
  bytes: 1900000,
  sentBytes: 3400000,
  totalBytes: 5300000,
  oldestAt: DateTime.utc(2026, 11, 28, 6, 30),
);

/// Nothing waits; one kept upload of 44,236 bytes is blocked by a 409 that
/// names no error code.
const PendingUploadSummary blockedOnly = PendingUploadSummary(
  blockedParts: 1,
  blockedBytes: 44236,
  blockedCode: sessionConflictCode,
);

/// Two kept uploads of 44,236 bytes in all, blocked because they were
/// prepared for another account.
const PendingUploadSummary blockedOtherAccount = PendingUploadSummary(
  blockedParts: 2,
  blockedBytes: 44236,
  blockedCode: destinationChangedCode,
);

/// [waiting] with one blocked upload of 44,236 bytes beside it.
final PendingUploadSummary waitingAndBlocked = PendingUploadSummary(
  parts: waiting.parts,
  items: waiting.items,
  bytes: waiting.bytes,
  totalBytes: waiting.totalBytes,
  oldestAt: waiting.oldestAt,
  blockedParts: 1,
  blockedBytes: 44236,
  blockedCode: sessionConflictCode,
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
    failureType: ApiFailureType.clientError,
  ),
);

/// A mocked sync service with live values, real upload
/// choices over a memory store, a gate over a scripted connection, a real
/// [ConnectivityState] and the controller under test.
class UploadQueueFixture {
  UploadQueueFixture({
    PendingUploadSummary summary = PendingUploadSummary.none,
    SyncRunSnapshot run = const SyncRunSnapshot(),
    bool wifiOnly = true,
    bool uploadAfterSync = true,
    ConnectivityResult connection = ConnectivityResult.wifi,
    SettingsStore? store,
  }) : connectionNow = connection,
       preferences = UploadPreferencesStorage(store ?? testSettings),
       summaryRx = Rx<PendingUploadSummary>(summary),
       runRx = Rx<SyncRunSnapshot>(run) {
    when(() => sync.pendingSummary).thenReturn(summaryRx);
    when(() => sync.run).thenReturn(runRx);
    when(() => sync.kinds).thenReturn(kindsRx);
    when(() => sync.restorePending()).thenAnswer((_) async {
      final gate = restoreGate;
      if (gate != null) await gate.future;
    });
    preferences.wifiOnly.value = wifiOnly;
    preferences.afterSync.value = uploadAfterSync;
    when(
      () => sync.retryLastUpload(
        useMobileDataOnce: any(named: 'useMobileDataOnce'),
      ),
    ).thenAnswer((call) async {
      retries++;
      if (call.namedArguments[#useMobileDataOnce] == true) onceRetries++;
      final gate = retryGate;
      if (gate != null) await gate.future;
      return retryOutcome();
    });
  }

  final MockSyncOrchestrator sync = MockSyncOrchestrator();
  final ConnectivityState connectivity = ConnectivityState();
  final UploadPreferencesStorage preferences;

  /// The server the phone is signed in to; expire its token to sign out.
  final ServerConnection server = testServer();
  final StreamController<List<ConnectivityResult>> connectionChanges =
      StreamController<List<ConnectivityResult>>.broadcast();
  late final UploadNetworkGate network = UploadNetworkGate(
    preferences: preferences,
    check: () async => [connectionNow],
    changes: connectionChanges.stream,
  );

  /// What `connectivity_plus` reports now.
  ConnectivityResult connectionNow;
  final Rx<PendingUploadSummary> summaryRx;
  final Rx<SyncRunSnapshot> runRx;
  final Rx<SyncKindsSnapshot> kindsRx = Rx(SyncKindsSnapshot.initial());

  int retries = 0;
  int onceRetries = 0;
  Completer<void>? restoreGate;
  Completer<void>? retryGate;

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
    Get.put(network);
    final controller = UploadQueueController(
      sync: sync,
      connectivity: connectivity,
      preferences: preferences,
      network: network,
      server: server,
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
