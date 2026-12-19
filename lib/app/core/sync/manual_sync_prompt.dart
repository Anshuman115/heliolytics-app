import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/widgets/bluetooth_off_dialog.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';

/// Runs a user-initiated sync through the one manual policy. Bluetooth off
/// opens the shared dialog; a missing permission is explained with the same
/// outcome message and stays retryable.
Future<SyncRunOutcome> runManualSyncPromptingBluetooth(
  SyncOrchestratorService sync,
) async {
  final outcome = await sync.manualSync();
  if (outcome is SyncFailed) {
    if (outcome.cause == SyncFailureCause.bluetoothOff) {
      _showBluetoothPrompt(sync);
    } else if (outcome.cause == SyncFailureCause.permissionMissing) {
      if (Get.context != null) Get.snackbar('Sync', outcome.message);
    }
  }
  return outcome;
}

void _showBluetoothPrompt(SyncOrchestratorService sync) {
  if (Get.context == null || (Get.isDialogOpen ?? false)) return;
  Get.dialog<void>(
    BluetoothOffDialog(
      onLater: () {
        Get.back<void>();
        sync.cancelManualResume();
      },
      onTurnOn: () {
        Get.back<void>();
        unawaited(_turnBluetoothOnThenSync(sync));
      },
    ),
    barrierDismissible: false,
  );
}

Future<void> _turnBluetoothOnThenSync(SyncOrchestratorService sync) async {
  try {
    await Get.find<BandSessionService>().turnBluetoothOn();
  } catch (_) {
    // The request stays armed; the next manual entry re-reads the radio.
  }
  await sync.manualSync();
}
