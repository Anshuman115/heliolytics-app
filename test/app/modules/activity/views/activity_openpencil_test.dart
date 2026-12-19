// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/activity/views/activity_view.dart';

import '../../../core/support/screen_harness.dart';
import 'activity_view_test_support.dart';

Widget _page(ActivityViewFixture fixture) {
  fixture.put();
  return const ActivityView();
}

void main() {
  screenCaptureTests('day-details/activity', {
    'outdoor-run': () => _page(ActivityViewFixture()..daily()),
    'auto-walking': () => _page(ActivityViewFixture()..autoWalking()),
    'yoga': () => _page(ActivityViewFixture()..yoga()),
    'no-hr': () => _page(ActivityViewFixture()..noHr()),
    'no-zones': () => _page(ActivityViewFixture()..noZones()),
    'no-key-stats': () => _page(ActivityViewFixture()..noKeyStats()),
    'no-detail': () => _page(ActivityViewFixture()..noDetail()),
    '10-manual-summary': () => _page(ActivityViewFixture()..manualSummary()),
    '11-phone-without-heart-rate': () =>
        _page(ActivityViewFixture()..phoneNoHeartRate()),
    'unavailable': () => _page(ActivityViewFixture()..unavailable()),
    'error': () => _page(ActivityViewFixture()..error()),
    'loading': () => _page(ActivityViewFixture()..loading()),
  });
}
