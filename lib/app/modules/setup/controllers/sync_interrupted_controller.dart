import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/data/services/sync/sync_window.dart';
import 'package:heliolytics/app/modules/setup/controllers/first_sync_controller.dart';

/// Setup step 5 after the strap link dropped during the first sync.
///
/// Reconnect starts the first sync again through the orchestrator. At most
/// one call is open: a second tap gets the open call, and a call that was
/// replaced never moves the page.
class SyncInterruptedController extends GetxController {
  SyncInterruptedController({required SyncOrchestratorService sync})
    : _sync = sync;

  final SyncOrchestratorService _sync;

  Future<void>? _inFlight;
  int _generation = 0;

  /// True while a reconnect is running.
  final RxBool reconnecting = false.obs;

  /// The days the first sync reaches back.
  int get days => initialSyncBackfillDays;

  /// Runs the first sync again. A drop again keeps this page; any other end
  /// leaves setup the way the first start did.
  Future<void> reconnect() {
    final open = _inFlight;
    if (open != null) return open;
    final generation = ++_generation;
    reconnecting.value = true;
    final call = _run(generation).whenComplete(() {
      if (generation != _generation) return;
      _inFlight = null;
      reconnecting.value = false;
    });
    _inFlight = call;
    return call;
  }

  Future<void> _run(int generation) async {
    final outcome = await _sync.startSetupSync();
    if (generation != _generation) return;
    final dropped =
        outcome is SyncFailed && outcome.cause == SyncFailureCause.linkDropped;
    if (dropped) return;
    FirstSyncController.leaveSetup();
    Get.snackbar('First sync', outcome.message);
  }
}
