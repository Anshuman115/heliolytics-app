import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/core/sync/manual_sync_prompt.dart';

/// The Sync details states OpenPencil draws, plus the two a run leaves behind that
/// OpenPencil draws no frame for.
enum SyncKindsPageState {
  /// No run has started since the app opened.
  idle,

  /// A run is open; one kind is pulling.
  progress,

  /// The last run left at least one kind failed.
  failed,

  /// The last run left every kind done.
  done,
}

/// Sync details: the last sync of every kind, with a retry for the failed
/// ones. The data is the orchestrator's read model; this class only reads it
/// and starts a sync.
class SyncKindsController extends GetxController {
  SyncKindsController({required SyncOrchestratorService sync}) : _sync = sync;

  final SyncOrchestratorService _sync;

  final List<StreamSubscription<Object?>> _subscriptions = [];
  Future<void>? _inFlight;
  int _generation = 0;

  /// True while a retry started here is running.
  final RxBool retrying = false.obs;

  @override
  void onInit() {
    super.onInit();
    _subscriptions.addAll([
      _sync.kinds.listen((_) => update()),
      _sync.run.listen((_) => update()),
    ]);
  }

  SyncKindsSnapshot get kinds => _sync.kinds.value;

  bool get running => _sync.run.value.isRunning;

  /// True while the run only sends data to the server.
  bool get uploading => _sync.run.value.isUploading;

  /// True while a saved upload is sent again without reading the strap, so no
  /// kind has a state of its own.
  bool get resending => uploading && kinds.position == 0;

  /// The live run snapshot: its phase, its kind and the confirmed units.
  SyncRunSnapshot get run => _sync.run.value;

  /// How far the run has got, 0 to 100.
  int get progressPct => _sync.run.value.progressPct;

  SyncKindsPageState get state {
    if (running) return SyncKindsPageState.progress;
    if (kinds.failedCount > 0) return SyncKindsPageState.failed;
    return kinds.hasRun ? SyncKindsPageState.done : SyncKindsPageState.idle;
  }

  /// Kinds the run has not reached.
  int get waitingCount =>
      kinds.entries.where((e) => e.status == SyncKindStatus.waiting).length;

  /// Sends the next sync. Another call while one is open returns the open
  /// one; a result from a call that has been replaced is dropped.
  ///
  /// A sync also sends any held upload first, and fetches every kind the
  /// server has not confirmed, so one action retries every failed kind. On a
  /// failure the kinds keep what they had and the Strap page shows the
  /// typed cause.
  Future<void> retry() {
    final open = _inFlight;
    if (open != null) return open;
    final generation = ++_generation;
    retrying.value = true;
    final call = _guard().whenComplete(() {
      if (generation != _generation) return;
      _inFlight = null;
      retrying.value = false;
    });
    _inFlight = call;
    return call;
  }

  Future<void> _guard() async {
    try {
      await runManualSyncPromptingBluetooth(_sync);
    } catch (error) {
      AppLogger.instance.log(
        'Sync details retry failed',
        tag: 'sync',
        error: error,
      );
    }
  }

  @override
  void onClose() {
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    super.onClose();
  }
}
