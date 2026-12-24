// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_settings_service.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/strap/views/strap_view.dart';

import '../../../core/support/screen_harness.dart';
import '../strap_test_support.dart';

Widget _screen(StrapFixture fixture) {
  fixture.put();
  return const StrapView();
}

/// A stopped run needs one live progress value first, or the controller has
/// no last progress to show in the banner.
Widget _syncErrorScreen() {
  final fixture = StrapFixture(
    runState: running(progress: 41),
    initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
    healthState: healthReady(reported: 85, choice: 85),
  );
  fixture.put();
  fixture.runRx.value = running(progress: 41);
  fixture.runRx.value = const SyncRunSnapshot(
    outcome: SyncFailed(
      'Cloud rejected the sync.',
      failureType: ApiFailureType.clientError,
    ),
    progressPct: 41,
  );
  return const StrapView();
}

StrapFixture _settingsFixture() => StrapFixture(
  initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
  healthState: healthReady(reported: 85, choice: 85),
);

void main() {
  screenCaptureTests('strap/strap', {
    '17-workout-detection-and-sharing-rows': () => _screen(
      _settingsFixture()
        ..readings[StrapHealthSetting.broadcast] = const StrapHealthOff()
        ..detectionRx.value = true,
    ),
    '18-one-reading-off': () => _screen(
      _settingsFixture()
        ..readings[StrapHealthSetting.stress] = const StrapHealthOff(),
    ),
    '20-workout-detection-off': () => _screen(
      _settingsFixture()
        ..readings[StrapHealthSetting.broadcast] = const StrapHealthOff()
        ..detectionRx.value = false,
    ),
    '21-workout-detection-not-set': () => _screen(
      _settingsFixture()
        ..readings[StrapHealthSetting.broadcast] = const StrapHealthOff(),
    ),
    'connected': () => _screen(
      StrapFixture(
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
        healthState: healthReady(reported: 85, choice: 85),
      ),
    ),
    'connecting': () => _screen(
      StrapFixture(
        bandState: const BandSessionSnapshot(
          linkState: BandLinkState.connecting,
        ),
        initialLastSyncAt: strapNow.subtract(const Duration(hours: 3)),
        healthState: healthReady(reported: 85, choice: 85),
      ),
    ),
    'disconnected': () => _screen(
      StrapFixture(
        bandState: unreachableBand,
        initialBattery: 84,
        initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
        healthState: healthReady(reported: 85, choice: 85),
      ),
    ),
    'bluetooth-off': () => _screen(
      StrapFixture(
        bandState: unlinked,
        initialBattery: 84,
        initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
        healthState: healthReady(reported: 85, choice: 85),
      )..bluetooth = BandRadioState.off,
    ),
    'key-required': () => _screen(
      StrapFixture(
        initialHasKey: false,
        initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
        healthState: healthReady(reported: 85, choice: 85),
      ),
    ),
    'ready-never-synced': () => _screen(
      StrapFixture(
        bandState: unlinked,
        initialBattery: 92,
        healthState: healthPhase(StrapHealthConfigPhase.idle),
      ),
    ),
    'status-unavailable': () => _screen(
      StrapFixture(
        initialIdentityFails: true,
        initialBattery: null,
        healthState: healthPhase(StrapHealthConfigPhase.idle),
      ),
    ),
    'sync-error': _syncErrorScreen,
    'syncing-61': () => _screen(
      StrapFixture(
        runState: running(
          progress: 61,
          startedAt: strapNow.subtract(const Duration(minutes: 6)),
        ),
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
        healthState: healthReady(reported: 85, choice: 85),
      ),
    ),
    'upload-complete': () => _screen(
      StrapFixture(
        runState: stopped(const SyncAccepted()),
        initialLastSyncAt: strapNow,
        healthState: healthReady(reported: 85, choice: 85),
      ),
    ),
    'applying': () => _screen(
      StrapFixture(
        healthState: healthPhase(StrapHealthConfigPhase.applying),
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
      ),
    ),
    'battery-unknown': () => _screen(
      StrapFixture(
        initialBattery: null,
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
        healthState: healthReady(reported: 85, choice: 85),
      ),
    ),
    'mismatch': () => _screen(
      StrapFixture(
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
        healthState: healthReady(reported: 90, choice: 85),
      ),
    ),
    'spo2-error': () => _screen(
      StrapFixture(
        healthState: healthPhase(StrapHealthConfigPhase.error),
        initialLastSyncAt: strapNow.subtract(const Duration(hours: 3)),
      ),
    ),
    'spo2-loading': () => _screen(
      StrapFixture(
        healthState: healthPhase(StrapHealthConfigPhase.loading),
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
      ),
    ),
    'strap-unknown': () => _screen(
      StrapFixture(
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
        healthState: healthReady(reported: null, choice: 85),
      ),
    ),
    'upload-failed': () => _screen(
      StrapFixture(
        runState: stopped(
          const SyncFailed(
            'Upload failed',
            hasPendingUpload: true,
            canRetryUpload: true,
            failureType: ApiFailureType.serverBusy,
          ),
        ),
        initialLastSyncAt: strapNow.subtract(const Duration(hours: 3)),
        healthState: healthReady(reported: 85, choice: 85),
      ),
    ),
  });
}
