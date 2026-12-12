// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/sleep_plan/views/morning_summary_view.dart';

import '../../../core/support/screen_harness.dart';
import 'sleep_rows_test_support.dart';

Widget _screen(MorningSummaryFixture fixture) {
  fixture.put();
  return const MorningSummaryView();
}

void main() {
  screenCaptureTests('sleep/morning-summary', {
    '00-hit-the-plan': () => _screen(MorningSummaryFixture.hit()),
    '01-missed': () => _screen(MorningSummaryFixture.missed()),
    '02-woke-before-the-alarm': () =>
        _screen(MorningSummaryFixture.wokeBeforeAlarm()),
  });
}
