// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/sleep_score/views/sleep_score_view.dart';

import '../../../core/support/screen_harness.dart';
import '../sleep_score_test_support.dart';

Widget _screen(SleepScoreFixture fixture) {
  fixture.put();
  return const SleepScoreView();
}

void main() {
  screenCaptureTests('sleep/what-shaped-the-score', {
    '00-time-asleep-staying-asleep-rated': () =>
        _screen(SleepScoreFixture.rated()),
    '01-detail': () => _screen(SleepScoreFixture.detail()),
    '02-loading': () => _screen(SleepScoreFixture.loading()),
    '03-no-score': () => _screen(SleepScoreFixture.noScore()),
  });
}
