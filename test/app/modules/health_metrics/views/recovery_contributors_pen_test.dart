// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/health_metrics/views/recovery_contributors_view.dart';

import '../../../core/support/screen_harness.dart';
import '../health_metrics_test_support.dart';

Widget _screen(RecoveryContributorsFixture fixture, {bool detail = false}) {
  final controller = fixture.put();
  if (detail) controller.detailName.value = 'hrv';
  return const RecoveryContributorsView();
}

void main() {
  screenCaptureTests('health-metrics/recovery-contributors', {
    '00-nine': () => _screen(RecoveryContributorsFixture.nine()),
    '01-some-missing': () => _screen(RecoveryContributorsFixture.someMissing()),
    '02-one-detail': () => _screen(
      RecoveryContributorsFixture.nine(note: 'right in your normal'),
      detail: true,
    ),
    '03-loading': () => _screen(RecoveryContributorsFixture.loading()),
    '04-failed': () => _screen(RecoveryContributorsFixture.failed()),
    '05-offline': () => _screen(RecoveryContributorsFixture.offline()),
  });
}
