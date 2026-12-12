// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/sleep_plan/views/wake_buzz_view.dart';

import '../../../core/support/screen_harness.dart';
import 'sleep_rows_test_support.dart';

Widget _screen(WakeBuzzFixture fixture) {
  fixture.put();
  return const WakeBuzzView();
}

void main() {
  screenCaptureTests('sleep/wake-buzz', {
    '00-off': () => _screen(WakeBuzzFixture.off()),
    '01-on-06-30-days-pattern': () => _screen(WakeBuzzFixture.on()),
    '02-strap-lost': () => _screen(WakeBuzzFixture.strapLost()),
  });
}
