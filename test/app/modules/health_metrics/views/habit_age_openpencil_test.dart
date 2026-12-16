// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/modules/health_metrics/views/habit_age_view.dart';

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
    '02-building': () => _screen(HabitAgeFixture.building()),
    '03-not-enough-data': () => _screen(HabitAgeFixture.notEnoughData()),
    '04-needs-profile': () => _screen(HabitAgeFixture.needsProfile()),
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
