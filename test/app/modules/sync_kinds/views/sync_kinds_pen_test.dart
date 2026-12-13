// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/utils/error_messages.dart';
import 'package:heliolytics/app/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/setup/controllers/sync_interrupted_controller.dart';
import 'package:heliolytics/app/modules/setup/views/sync_interrupted_view.dart';
import 'package:heliolytics/app/modules/strap/views/strap_view.dart';
import 'package:heliolytics/app/modules/sync_kinds/views/sync_kinds_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../../strap/strap_test_support.dart';
import '../sync_kinds_test_support.dart';

/// The Strap page over a mocked orchestrator that holds [kinds] and [run].
Widget _strap({
  required SyncRunSnapshot run,
  required SyncKindsSnapshot kinds,
  Duration lastSync = const Duration(minutes: 12),
}) {
  final fixture = StrapFixture(
    runState: run,
    kindsState: kinds,
    initialLastSyncAt: strapNow.subtract(lastSync),
    healthState: healthReady(reported: 85, choice: 85),
  );
  fixture.put();
  return const StrapView();
}

Widget _details({
  required SyncKindsSnapshot kinds,
  SyncRunSnapshot run = const SyncRunSnapshot(),
}) {
  SyncKindsFixture(kindsState: kinds, runState: run).put();
  return const SyncKindsView();
}

SyncRunSnapshot _failed(
  SyncFailureCause cause, {
  String message = 'Sync failed',
  bool pending = false,
}) => stopped(
  SyncFailed(
    message,
    cause: cause,
    hasPendingUpload: pending,
    canRetryUpload: pending,
  ),
);

void main() {
  const twoDone = [SyncKind.activity, SyncKind.heartRate];
  final allDone = kindsWith(done: SyncKind.values);

  screenCaptureTests('strap/sync-by-kind', {
    '00-syncing-sleep': () => _strap(
      run: running(progress: 61),
      kinds: kindsWith(done: twoDone, pulling: SyncKind.sleep),
    ),
    '01-per-kind-progress': () => _details(
      kinds: kindsWith(
        done: twoDone,
        pulling: SyncKind.sleep,
        rowsByKind: {SyncKind.activity: 2880},
      ),
      run: running(progress: 61),
    ),
    '02-one-kind-failed': () => _details(
      kinds: kindsWith(
        done: allKindsBut({SyncKind.breathingRate}),
        failed: [SyncKind.breathingRate],
      ),
    ),
    '03-done': () => _strap(
      run: stopped(const SyncAccepted()),
      kinds: allDone,
      lastSync: Duration.zero,
    ),
    '04-preparing': () => _strap(
      run: running(phase: SyncPhase.connecting),
      kinds: kindsWith(hasRun: true),
    ),
    '05-link-dropped': () => _strap(
      run: _failed(SyncFailureCause.linkDropped),
      kinds: kindsWith(done: firstKinds(6), failed: [SyncKind.hrRecovery]),
    ),
    '06-upload-waiting-offline': () => _strap(
      run: _failed(SyncFailureCause.other, pending: true),
      kinds: allDone,
      lastSync: Duration.zero,
    ),
  });

  screenCaptureTests('strap/sync-failures', {
    '00-cloud-config-missing': () => _strap(
      run: _failed(
        SyncFailureCause.cloudNotConfigured,
        message: cloudApiNotConfiguredMessage,
      ),
      kinds: SyncKindsSnapshot.initial(),
      lastSync: const Duration(days: 2),
    ),
    '01-disconnected-while-syncing': () => _strap(
      run: _failed(SyncFailureCause.linkDropped),
      kinds: kindsWith(hasRun: true),
      lastSync: const Duration(days: 2),
    ),
    '02-disconnected-during-setup': () {
      final fixture = SyncKindsFixture();
      Get.put(SyncInterruptedController(sync: fixture.sync));
      return const SyncInterruptedView();
    },
    '03-generic-sync-failure': () => _strap(
      run: _failed(SyncFailureCause.other),
      kinds: SyncKindsSnapshot.initial(),
      lastSync: const Duration(days: 2),
    ),
    '04-health-settings-failed': () => _strap(
      run: _failed(SyncFailureCause.strapSettings),
      kinds: SyncKindsSnapshot.initial(),
      lastSync: const Duration(days: 2),
    ),
    '05-band-unavailable': () => _strap(
      run: _failed(SyncFailureCause.bandBusy),
      kinds: SyncKindsSnapshot.initial(),
      lastSync: const Duration(days: 2),
    ),
  });
}
