// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/you/views/you_view.dart';

import '../../../core/support/screen_harness.dart';
import '../you_test_support.dart';

Widget _screen(YouFixture fixture) {
  fixture.put();
  return const YouView();
}

void main() {
  screenCaptureTests('you-settings/you', {
    'loaded': () =>
        _screen(YouFixture.loaded(syncedAgo: const Duration(minutes: 12))),
    'profile-empty': () => _screen(
      YouFixture.profileEmpty(syncedAgo: const Duration(minutes: 12)),
    ),
    'scores-missing': () =>
        _screen(YouFixture.scoresMissing(syncedAgo: Duration.zero)),
    'no-records': () =>
        _screen(YouFixture.noRecords(syncedAgo: const Duration(days: 2))),
    'records-loading': () =>
        _screen(YouFixture.recordsLoading(syncedAgo: Duration.zero)),
    'records-error': () =>
        _screen(YouFixture.recordsError(syncedAgo: const Duration(hours: 3))),
    'band-off': () =>
        _screen(YouFixture.bandOff(syncedAgo: const Duration(hours: 3))),
    'band-setup': () =>
        _screen(YouFixture.bandSetup(syncedAgo: const Duration(days: 2))),
    'band-forwarding': () => _screen(
      YouFixture.bandForwarding(syncedAgo: const Duration(minutes: 12)),
    ),
    'band-disconnected': () => _screen(
      YouFixture.bandDisconnected(syncedAgo: const Duration(days: 2)),
    ),
    'cloud-missing': () =>
        _screen(YouFixture.cloudMissing(syncedAgo: const Duration(hours: 3))),
    'key-missing': () =>
        _screen(YouFixture.keyMissing(syncedAgo: const Duration(minutes: 12))),
    '12-offline': () =>
        _screen(YouFixture.offline(syncedAgo: const Duration(minutes: 12))),
    '13-load-failed': () => _screen(
      YouFixture.profileFailed(syncedAgo: const Duration(minutes: 12)),
    ),
  });
}
