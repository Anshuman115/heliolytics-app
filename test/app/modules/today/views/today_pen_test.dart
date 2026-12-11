// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/modules/today/views/today_view.dart';

import '../../../core/support/screen_harness.dart';
import '../today_test_support.dart';

Widget _screen(TodayFixture fixture) {
  Get.put(fixture.put());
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
  });
}
