// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/night/views/night_view.dart';

import '../../../core/support/screen_harness.dart';
import '../night_test_support.dart';

Widget _screen(NightFixture fixture) {
  fixture.put();
  return const NightView();
}

void main() {
  screenCaptureTests('day-details/t4-night', {
    'good-night': () => _screen(NightFixture.good()),
    'broken-night': () => _screen(NightFixture.broken()),
    'with-naps': () => _screen(NightFixture.withNaps()),
    'cut-timeline': () => _screen(NightFixture.cutTimeline()),
    'no-timeline': () => _screen(NightFixture.noTimeline()),
    'not-worn': () => _screen(NightFixture.notWorn()),
    'loading': () => _screen(NightFixture.loading()),
    'error': () => _screen(NightFixture.failed()),
  });
}
