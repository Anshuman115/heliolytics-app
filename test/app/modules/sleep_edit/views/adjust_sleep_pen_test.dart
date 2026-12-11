// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/modules/sleep_edit/views/adjust_sleep_view.dart';

import '../../../core/support/screen_harness.dart';
import '../sleep_edit_test_support.dart';

Widget _screen(AdjustSleepFixture fixture) {
  fixture.put();
  return const AdjustSleepView();
}

void main() {
  setUpAll(registerSleepEditFallbacks);
  screenCaptureTests('sleep/adjust-sleep', {
    '00-trim-bar': () => _screen(AdjustSleepFixture.trimBar()),
    '01-trimming': () => _screen(AdjustSleepFixture.trimming()),
    '02-nap-trim': () => _screen(AdjustSleepFixture.nap()),
    '03-saved': () => _screen(AdjustSleepFixture.saved()),
    '04-invalid-times': () => _screen(AdjustSleepFixture.invalid()),
    '05-save-failed': () => _screen(AdjustSleepFixture.saveFailed()),
  });
}
