// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/modules/hr_zones/views/hr_zones_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../hr_zones_test_support.dart';

final Map<String, HrZonesScreen> _screens = {};

Widget _screen(String stem, HrZonesScreen screen) {
  _screens[stem] = screen;
  screen.put();
  return const HrZonesView();
}

Future<void> _beforeCapture(WidgetTester tester, String stem) async {
  final controller = _screens[stem]?.controller;
  if (controller == null) return;
  switch (stem) {
    case '01-editing-an-edge':
      controller.openEdgeSheet(3);
    case '02-reset-confirm':
      controller.openResetConfirm();
    case '03-saved':
      controller.saved.value = true;
    case '04-set-max-sheet':
      controller.openMaxSheet();
    case '05-saving':
      controller.openEdgeSheet(3);
      controller.saving.value = true;
    case '06-save-failed':
      controller.openEdgeSheet(3);
      controller.saveFailed.value = true;
    default:
      break;
  }
  await tester.pumpAndSettle();
}

void main() {
  screenCaptureTests(
    'workouts/hr-zones',
    {
      '00-five-zones': () => _screen('00-five-zones', HrZonesScreen()),
      '01-editing-an-edge': () =>
          _screen('01-editing-an-edge', HrZonesScreen()),
      '02-reset-confirm': () => _screen(
        '02-reset-confirm',
        HrZonesScreen(profile: openPencilCustomHrZones),
      ),
      '03-saved': () => _screen(
        '03-saved',
        HrZonesScreen(profile: openPencilCustomHrZones),
      ),
      '04-set-max-sheet': () =>
          _screen('04-set-max-sheet', HrZonesScreen()),
      '05-saving': () => _screen('05-saving', HrZonesScreen()),
      '06-save-failed': () => _screen('06-save-failed', HrZonesScreen()),
      '07-loading': () =>
          _screen('07-loading', HrZonesScreen(pending: true)),
      '08-load-error': () =>
          _screen('08-load-error', HrZonesScreen(fails: true)),
    },
    beforeCapture: _beforeCapture,
  );
}
