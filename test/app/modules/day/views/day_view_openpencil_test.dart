// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/day/views/day_view.dart';

import '../../../core/support/screen_harness.dart';
import 'day_view_test_support.dart';

Widget _screen(DayViewFixture fixture) {
  fixture.put();
  return const DayView();
}

void main() {
  screenCaptureTests('day-details/day', {
    'loaded': () => _screen(DayViewFixture()..loaded()),
    'past-day': () => _screen(DayViewFixture()..pastDay()),
    'no-activities': () => _screen(DayViewFixture()..noActivities()),
    'no-trend': () => _screen(DayViewFixture()..noTrend()),
    'needs-profile': () => _screen(DayViewFixture()..needsProfile()),
    'hr-missing': () => _screen(DayViewFixture()..hrMissing()),
    'loading': () => _screen(DayViewFixture()..loading()),
    'error': () => _screen(DayViewFixture()..error()),
    'strain-sheet': () => _screen(DayViewFixture()..loaded(strainSheet: true)),
    '09-workout-suggestion': () =>
        _screen(DayViewFixture()..workoutSuggestion()),
  });
}
