// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/modules/body/views/body_view.dart';

import '../../../core/support/screen_harness.dart';
import '../body_test_support.dart';

Widget _screen(BodyFixture fixture) {
  fixture.put();
  return const BodyView();
}

void main() {
  screenCaptureTests('day-details/body', {
    'latest': () => _screen(BodyFixture()..latest()),
    'live': () => _screen(
      BodyFixture()
        ..latest()
        ..setLive(const LiveHrState(phase: LiveHrPhase.fresh, bpm: 78)),
    ),
    'connecting': () => _screen(
      BodyFixture()
        ..latest()
        ..setLive(const LiveHrState(phase: LiveHrPhase.waiting)),
    ),
    'start-failed': () => _screen(
      BodyFixture()
        ..latest()
        ..startFailed(),
    ),
    'strap-lost': () => _screen(
      BodyFixture()
        ..latest()
        ..strapLost(),
    ),
    'resting': () => _screen(BodyFixture()..resting()),
    'no-data': () => _screen(BodyFixture()..noData()),
    'out-of-range': () => _screen(BodyFixture()..outOfRange()),
    'empty-day': () => _screen(BodyFixture()..emptyDay()),
    'loading': () => _screen(BodyFixture()..loading()),
    'error': () => _screen(BodyFixture()..error()),
    'baseline': () => _screen(BodyFixture()..baseline()),
    'spo2-missing': () => _screen(BodyFixture()..spo2Missing()),
    'hr-detail': () => _screen(BodyFixture()..hrDetail()),
    'spot-readings': () => _screen(BodyFixture()..spotReadings()),
    'no-spot-readings': () => _screen(BodyFixture()..noSpotReadings()),
    'no-second-by-second-data': () => _screen(
      BodyFixture()..hrDetail(points: false),
    ),
  });
}
