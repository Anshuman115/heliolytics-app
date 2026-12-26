import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/setup/controllers/first_sync_controller.dart';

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

  /// True when the last reconnect dropped or failed too.
  final RxBool failedAgain = false.obs;

  /// Runs the first sync again. A drop again keeps this page; any other end
  /// leaves setup the way the first start did.
  Future<void> reconnect() {
    final open = _inFlight;
    if (open != null) return open;
    final generation = ++_generation;
    reconnecting.value = true;
    failedAgain.value = false;
    final call = _run(generation).whenComplete(() {
      if (generation != _generation) return;
      _inFlight = null;
      reconnecting.value = false;
    });
    _inFlight = call;
    return call;
  }

  Future<void> _run(int generation) async {
    final SyncRunOutcome outcome;
    try {
      outcome = await _sync.startSetupSync();
    } catch (error) {
      AppLogger.instance.log(
        'Setup reconnect failed',
        tag: 'setup',
        error: error,
      );
      if (generation == _generation) failedAgain.value = true;
      return;
    }
    if (generation != _generation) return;
    if (outcome is SyncFailed &&
        outcome.cause == SyncFailureCause.linkDropped) {
      failedAgain.value = true;
      return;
    }
    FirstSyncController.leaveSetup();
    Get.snackbar('First sync', outcome.message);
  }
}
