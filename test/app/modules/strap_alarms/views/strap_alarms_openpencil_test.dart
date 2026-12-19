// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/modules/strap_alarms/controllers/strap_alarms_controller.dart';
import 'package:heliolytics/app/modules/strap_alarms/views/strap_alarms_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../strap_alarms_test_support.dart';

final Map<String, StrapAlarmsController> _controllers = {};

Widget _screen(String stem, AlarmsFixture fixture) {
  _controllers[stem] = fixture.put();
  return const StrapAlarmsView();
}

/// Monday 07:00 IST on 7 December 2026: OpenPencil draws the 06:30 alarm
/// first, its next ring on Tuesday.
final DateTime openPencilNow = DateTime.utc(2026, 12, 7, 1, 30);

AlarmsFixture _openPencilFixture() => AlarmsFixture(readAt: openPencilNow);

Widget _savingScreen(String stem, AlarmsFixture fixture) {
  return Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: _screen(stem, fixture),
    ),
  );
}

Future<void> _beforeCapture(WidgetTester tester, String stem) async {
  final controller = _controllers[stem];
  if (controller == null) return;
  switch (stem) {
    case '01-add-or-edit':
      controller.openAlarm(index: 0);
    case '03-delete-all-confirm':
      controller.askDeleteAll();
    case '04-saved':
      controller.saved.value = true;
    case '09-saving':
      controller.editingIndex.value = 0;
      controller.alarmSheetOpen.value = true;
      controller.saving.value = true;
    case '10-save-failed':
      controller.editingIndex.value = 0;
      controller.alarmSheetOpen.value = true;
      controller.saveFailed.value = true;
    default:
      break;
  }
  await tester.pumpAndSettle();
}

void main() {
  screenCaptureTests('strap/alarms', {
    '00-list': () => _screen('00-list', _openPencilFixture()),
    '01-add-or-edit': () => _screen('01-add-or-edit', _openPencilFixture()),
    '02-all-off': () => _screen(
      '02-all-off',
      AlarmsFixture(seeds: allOffSeeds, readAt: openPencilNow),
    ),
    '03-delete-all-confirm': () =>
        _screen('03-delete-all-confirm', _openPencilFixture()),
    '04-saved': () => _screen('04-saved', _openPencilFixture()),
    '05-empty': () => _screen(
      '05-empty',
      AlarmsFixture(seeds: const [], readAt: openPencilNow),
    ),
    '06-reading': () {
      final fixture = AlarmsFixture();
      fixture.strap.gate = Completer<void>();
      return _screen('06-reading', fixture);
    },
    '07-read-failed': () =>
        _screen('07-read-failed', AlarmsFixture(unreadable: true)),
    '08-strap-offline': () => _screen(
      '08-strap-offline',
      AlarmsFixture(
        bandState: unlinked,
        readAt: openPencilNow,
        readStamp: openPencilNow.subtract(const Duration(days: 2)),
      ),
    ),
    '09-saving': () => _savingScreen('09-saving', _openPencilFixture()),
    '10-save-failed': () => _screen('10-save-failed', _openPencilFixture()),
  }, beforeCapture: _beforeCapture);
}
