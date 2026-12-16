// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:heliolytics/app/data/models/strap_battery_status.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/strap_battery/views/strap_battery_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../strap_battery_test_support.dart';

Widget _screen(StrapBatteryFixture fixture) {
  fixture.put();
  return const StrapBatteryView();
}

void main() {
  screenCaptureTests('strap/battery', {
    'loading': () => _screen(
      StrapBatteryFixture(historyGate: true)..historyCompleter = Completer(),
    ),
    'offline': () => _screen(StrapBatteryFixture(offline: true)),
    'strap-away': () => _screen(
      StrapBatteryFixture(
        bandState: const BandSessionSnapshot(),
        syncedAt: batteryNow.subtract(const Duration(hours: 2)),
      ),
    ),
    'unknown': () => _screen(StrapBatteryFixture(savedLevel: null)),
    'history-failed': () =>
        _screen(StrapBatteryFixture(historyError: StateError('cloud'))),
    'charging': () => _screen(
      StrapBatteryFixture(
        battery: batteryStatus(
          62,
          charge: StrapChargeState.charging,
          chargeMinutes: 70,
          lastChargeAt: DateTime.utc(2026, 12, 11, 15, 10),
        ),
        history: openPencilHistory(
          levels: const [
            96,
            87,
            100,
            78,
            69,
            60,
            51,
            42,
            33,
            24,
            15,
            20,
            30,
            62,
          ],
        ),
      ),
    ),
    'critical-5': () => _screen(
      StrapBatteryFixture(
        battery: batteryStatus(5),
        history: openPencilHistory(
          drain: 10,
          levels: const [15, 92, 84, 78, 69, 60, 51, 42, 33, 24, 15, 20, 30, 5],
        ),
        syncedAt: batteryNow.subtract(const Duration(minutes: 3)),
      ),
    ),
    'low-15': () => _screen(
      StrapBatteryFixture(
        battery: batteryStatus(15),
        history: openPencilHistory(
          levels: const [
            96,
            42,
            15,
            92,
            84,
            78,
            69,
            60,
            51,
            42,
            15,
            15,
            15,
            15,
          ],
        ),
      ),
    ),
    'draining-fast': () => _screen(
      StrapBatteryFixture(
        battery: batteryStatus(61),
        history: openPencilHistory(
          levels: const [
            96,
            87,
            100,
            78,
            69,
            60,
            51,
            42,
            33,
            24,
            15,
            92,
            83,
            61,
          ],
        ),
        syncedAt: batteryNow.subtract(const Duration(minutes: 5)),
      ),
    ),
    'loaded': () => _screen(StrapBatteryFixture()),
  });
}
