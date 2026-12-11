// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_view.dart';

import '../../../core/support/screen_harness.dart';
import '../today_test_support.dart';

Widget _screen(TodayFixture fixture) {
  Get.put(fixture.put());
  addTearDown(() => Get.delete<TodayController>(force: true));
  return const TodayView();
}

void main() {
  setUpAll(() {
    registerFallbackValue(const DayBundle());
  });
  screenCaptureTests('today/today', {
    '00-good-morning': () => _screen(penGoodMorning()),
    '01-off-morning': () => _screen(penOffMorning()),
    '02-moderate': () => _screen(penModerate()),
    '03-loading': () => _screen(TodayFixture()..pending = true),
    '04-failed-to-load': () => _screen(penFailedToLoad()),
    '05-cloud-api-not-set': () => _screen(penCloudApiNotSet()),
    '06-no-data-for-day': () => _screen(penNoData()),
    '07-baseline-learning': () => _screen(penBaselineLearning()),
    '08-no-readiness-score': () => _screen(penNoReadiness()),
    '09-no-sleep-session': () => _screen(penNoSleep()),
    '10-no-activities': () => _screen(penNoActivities()),
    '11-partial-signals': () => _screen(penPartialSignals()),
    '12-stale': () => _screen(penStale()),
    '13-past-day-selected': () => _screen(penPastDay()),
    '14-calendar-sheet': () => _screen(penCalendarSheet()),
    '15-bluetooth-off': () => _screen(penBluetoothOff()),
    '16-body-section-loading': () => _screen(penBodyLoading()),
    '17-body-section-error': () => _screen(penBodyError()),
  });
  screenCaptureTests('today/evening', {
    '00-wind-down-in-35-min': () => _screen(penEveningWindDownSoon()),
    '01-wind-down-now': () => _screen(penEveningWindDownNow()),
  });
  screenCaptureTests('today/today-edges', {
    '00-battery-low': () => _screen(penBatteryLow()),
    '01-offline': () => _screen(penOffline()),
  });
  screenCaptureTests('today/evening-edges', {
    '00-loading': () => _screen(penEveningLoading()),
    '01-failed-to-load': () => _screen(penEveningFailedToLoad()),
    '02-no-day-data': () => _screen(penEveningNoData()),
    '03-offline': () => _screen(penEveningOffline()),
  });
}
