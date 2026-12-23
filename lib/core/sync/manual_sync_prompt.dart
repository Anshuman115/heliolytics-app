// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/sync/manual_sync_prompt_copy.dart';
import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/bluetooth_off_dialog.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';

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
      if (Get.context != null) {
        Get.snackbar(ManualSyncPromptCopy.noteTitle, outcome.message);
      }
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
        unawaited(sync.turnBluetoothOnAndSync());
      },
    ),
    barrierDismissible: false,
  );
}

/// One page's "Sync now": busy at once, repeat taps ignored, and the reason
/// kept when the run fails.
class ManualSync {
  ManualSync(this._sync);

  final SyncOrchestratorService _sync;

  final RxBool busy = false.obs;

  /// Why the last run failed, or null.
  final RxnString failure = RxnString();

  /// Syncs, then runs [reload] whatever the run reports.
  Future<void> run(Future<void> Function() reload) async {
    if (busy.value) return;
    busy.value = true;
    failure.value = null;
    try {
      final outcome = await runManualSyncPromptingBluetooth(_sync);
      if (outcome is SyncFailed) failure.value = outcome.message;
    } catch (error) {
      AppLogger.instance.log('Manual sync failed', tag: 'sync', error: error);
      failure.value = ManualSyncPromptCopy.failed;
    }
    try {
      await reload();
    } finally {
      busy.value = false;
    }
  }
}

/// The button for a [ManualSync], with the failure written under it.
class ManualSyncButton extends StatelessWidget {
  const ManualSyncButton({
    super.key,
    required this.sync,
    required this.label,
    required this.onPressed,
    this.kind = ButtonKind.primary,
  });

  final ManualSync sync;
  final String label;
  final VoidCallback onPressed;
  final ButtonKind kind;

  @override
  Widget build(BuildContext context) => Obx(() {
    final busy = sync.busy.value;
    final failure = sync.failure.value;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp8,
      children: [
        TdButton(
          label: busy ? ManualSyncPromptCopy.syncing : label,
          icon: busy ? TdIcons.loader : TdIcons.refreshCw,
          kind: kind,
          onPressed: busy ? null : onPressed,
        ),
        if (failure != null)
          Text(
            failure,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsLabel,
              color: context.td.mut,
            ),
          ),
      ],
    );
  });
}
