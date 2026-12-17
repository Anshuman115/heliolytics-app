// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/sleep_plan/views/sleep_plan_view.dart';

import '../../../core/support/screen_harness.dart';
import 'sleep_plan_view_support.dart';

Widget _screen(SleepPlanFixture fixture) {
  fixture.put();
  return const SleepPlanView();
}

void main() {
  screenCaptureTests('sleep/sleep-plan', {
    '00-not-set': () => _screen(SleepPlanFixture.notSet()),
    '01-set': () => _screen(SleepPlanFixture.set()),
    '08-save-failed': () => _screen(SleepPlanFixture.saveFailed()),
    '02-edit-wake': () => _screen(SleepPlanFixture.editWake()),
    '03-edit-need': () => _screen(SleepPlanFixture.editNeed()),
    '04-learning': () => _screen(SleepPlanFixture.learning()),
    '05-saved': () => _screen(SleepPlanFixture.saved()),
    '06-loading': () => _screen(SleepPlanFixture.loading()),
    '07-offline': () => _screen(SleepPlanFixture.offline()),
    '09-wind-down-entry': () => _screen(SleepPlanFixture.windDownEntry()),
  });
}
