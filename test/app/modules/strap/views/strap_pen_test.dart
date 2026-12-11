// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/strap/views/strap_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../strap_test_support.dart';

Widget _screen(StrapFixture fixture) {
  fixture.put();
  return const StrapView();
}

void main() {
  screenCaptureTests('strap/strap', {
    'connected': () => _screen(
      StrapFixture(
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
        healthState: healthReady(reported: 85, choice: 85),
      ),
    ),
    'disconnected': () => _screen(
      StrapFixture(
        bandState: unlinked,
        initialBattery: 84,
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
    'connecting': () => _screen(
      StrapFixture(
        bandState: const BandSessionSnapshot(
          linkState: BandLinkState.connecting,
        ),
        initialLastSyncAt: strapNow.subtract(const Duration(hours: 3)),
        healthState: healthReady(reported: 85, choice: 85),
      ),
    ),
  });
}
