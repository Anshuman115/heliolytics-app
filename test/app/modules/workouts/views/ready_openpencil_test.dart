// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/modules/workouts/views/ready_view.dart';

import '../../../core/support/screen_harness.dart';
import '../workouts_ready_support.dart';

Widget _screen(ReadyScreenFixture fixture) {
  fixture.put();
  return const ReadyView();
}

void main() {
  setUpAll(registerReadyFallbacks);
  screenCaptureTests('workouts/ready', {
    '00-distance-goal': () => _screen(ReadyScreenFixture.distance()),
    '01-time-goal': () => _screen(ReadyScreenFixture.time()),
    '02-heart-rate-zone-goal': () => _screen(ReadyScreenFixture.zone()),
    '03-run-intervals': () => _screen(ReadyScreenFixture.intervals()),
    '04-strength-plan': () => _screen(ReadyScreenFixture.strength()),
    '05-hiit-timed-tabata-40-20': () => _screen(ReadyScreenFixture.hiitTimed()),
    '06-game-periods': () => _screen(ReadyScreenFixture.game()),
    '07-indoor-outdoor-off': () => _screen(ReadyScreenFixture.indoor()),
    '08-last-time-figures': () => _screen(ReadyScreenFixture.noGoal()),
    '09-strap-not-connected': () =>
        _screen(ReadyScreenFixture.strapNotConnected()),
    '10-loading-saved-plans': () => _screen(ReadyScreenFixture.loading()),
    '11-error': () => _screen(ReadyScreenFixture.error()),
    '12-location-off': () => _screen(ReadyScreenFixture.locationOff()),
    '13-offline': () => _screen(ReadyScreenFixture.offline()),
    '14-save-intervals-sheet': () => _screen(ReadyScreenFixture.saveSheet()),
    '15-saving-intervals': () => _screen(ReadyScreenFixture.savingIntervals()),
    '16-intervals-saved-toast': () =>
        _screen(ReadyScreenFixture.intervalsSaved()),
    '17-save-failed': () => _screen(ReadyScreenFixture.saveFailed()),
    '18-mind-and-body': () => _screen(ReadyScreenFixture.mind()),
    '19-hiit-every-minute': () => _screen(ReadyScreenFixture.hiitEveryMinute()),
    '20-strap-battery-low': () => _screen(ReadyScreenFixture.strapBatteryLow()),
    '21-plan-limit': () => _screen(ReadyScreenFixture.planLimit()),
    '22-zones-edit': () => _screen(ReadyScreenFixture.zone()),
  });
}
