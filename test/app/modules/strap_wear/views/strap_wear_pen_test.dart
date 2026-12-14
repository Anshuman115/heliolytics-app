// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:heliolytics/app/data/models/strap_battery_status.dart';
import 'package:heliolytics/app/data/models/strap_wear_contact.dart';
import 'package:heliolytics/app/data/models/wear_segments.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/strap_wear/views/strap_wear_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../strap_wear_test_support.dart';

Widget _screen(StrapWearFixture fixture) {
  fixture.put();
  return const StrapWearView();
}

const _partSegments = [
  WearSegment(start: '00:00', end: '06:40', state: 'worn'),
  WearSegment(start: '06:40', end: '14:00', state: 'off'),
  WearSegment(start: '14:00', end: '22:00', state: 'worn'),
];

const _offSegments = [
  WearSegment(start: '00:00', end: '14:20', state: 'worn'),
  WearSegment(start: '14:20', end: '21:30', state: 'off'),
];

void main() {
  screenCaptureTests('strap/wear', {
    'loading': () => _screen(
      StrapWearFixture(todayGate: true)..todayCompleter = Completer(),
    ),
    'on-wrist': () => _screen(StrapWearFixture()),
    'loose-fit': () => _screen(
      StrapWearFixture(
        contact: StrapWearContact(
          contactScore: 2,
          reminderEnabled: true,
          weakSince: DateTime.utc(2026, 12, 11, 4, 30),
        ),
      ),
    ),
    'off-wrist': () => _screen(
      StrapWearFixture(today: penToday(wornMin: 800, segments: _offSegments)),
    ),
    'charging': () => _screen(
      StrapWearFixture(
        battery: const StrapBatteryStatus(
          flags: 0,
          level: 62,
          chargeState: StrapChargeState.charging,
        ),
      ),
    ),
    'part-day': () => _screen(
      StrapWearFixture(
        today: penToday(
          wornMin: 760,
          thresholdMin: 1080,
          segments: _partSegments,
        ),
      ),
    ),
    'strap-away': () => _screen(
      StrapWearFixture(
        bandState: const BandSessionSnapshot(),
        syncedAt: wearNow.subtract(const Duration(hours: 2)),
      ),
    ),
    'offline': () => _screen(StrapWearFixture(offline: true)),
    'history-failed': () =>
        _screen(StrapWearFixture(todayError: StateError('cloud'))),
    'no-permission': () => _screen(StrapWearFixture(granted: false)),
  });
}
