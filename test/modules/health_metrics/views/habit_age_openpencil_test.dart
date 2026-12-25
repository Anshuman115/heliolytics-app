// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/habit_age_week.dart';
import 'package:heliolytics/modules/health_metrics/views/habit_age_view.dart';

import '../../../core/support/screen_harness.dart';
import '../health_metrics_test_support.dart';

Widget _screen(HabitAgeFixture fixture) {
  fixture.put();
  return const HabitAgeView();
}

Future<void> _beforeCapture(WidgetTester tester, String stem) async {
  if (stem != '01-six-habits') return;
  await tester.drag(find.byType(Scrollable).first, const Offset(0, -260));
}

void main() {
  screenCaptureTests('health-metrics/habit-age', {
    '00-estimate': () => _screen(HabitAgeFixture.estimate()),
    '01-six-habits': () => _screen(HabitAgeFixture.estimate()),
    '02-building': () => _screen(
      HabitAgeFixture.withheld(
        HabitAgeWithheldReason.building,
        have: 18,
        need: 30,
      ),
    ),
    '03-not-enough-data': () => _screen(
      HabitAgeFixture.withheld(
        HabitAgeWithheldReason.notEnoughSleep,
        have: 12,
        need: 21,
      ),
    ),
    '04-needs-profile': () => _screen(
      HabitAgeFixture.withheld(HabitAgeWithheldReason.needsBirthDate),
    ),
    '05-info-sheet': () {
      final controller = HabitAgeFixture.estimate().put();
      controller.openInfo();
      return const HabitAgeView();
    },
    '06-loading': () => _screen(HabitAgeFixture.loading()),
    '07-failed': () => _screen(HabitAgeFixture.failed()),
    '08-offline': () => _screen(HabitAgeFixture.offline()),
  }, beforeCapture: _beforeCapture);
}
