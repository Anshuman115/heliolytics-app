// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/strap_alarm_slots.dart';
import 'package:heliolytics/app/modules/strap_alarms/controllers/strap_alarms_controller.dart';
import 'package:heliolytics/app/modules/strap_alarms/views/strap_alarms_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../strap_alarms_test_support.dart';

final Map<String, StrapAlarmsController> _controllers = {};

Widget _screen(String stem, AlarmsFixture fixture) {
  fixture.settings.enabled.value = true;
  fixture.settings.time.value = '06:30';
  fixture.settings.daysMask.value = '1111100';
  _controllers[stem] = fixture.put();
  return const StrapAlarmsView();
}

/// OpenPencil draws the hero slot first, its next alarm on Tuesday: the clock
/// sits Monday 07:00 IST, after the 06:30 alarm.
const StrapAlarmSlots openPencilSlots = StrapAlarmSlots(
  slots: [
    StrapAlarmSlot(
      id: 'slot-1',
      time: '06:30',
      daysMask: '1111100',
      enabled: true,
    ),
    StrapAlarmSlot(
      id: 'slot-2',
      time: '08:00',
      daysMask: '0000011',
      enabled: true,
    ),
    StrapAlarmSlot(
      id: 'slot-3',
      time: '14:20',
      daysMask: '1010000',
      enabled: false,
    ),
  ],
);

/// Monday 07:00 IST on 7 December 2026.
final DateTime openPencilNow = DateTime.utc(2026, 12, 7, 1, 30);

AlarmsFixture _openPencilFixture() {
  return AlarmsFixture(slotsValue: openPencilSlots, readAt: openPencilNow);
}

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
      controller.openAlarm(id: 'slot-1');
    case '03-delete-all-confirm':
      controller.askDeleteAll();
    case '04-saved':
      controller.saved.value = true;
    case '08-strap-offline':
      controller.lastReadAt.value = controller.now.subtract(
        const Duration(days: 2),
      );
    case '09-saving':
      controller.editingSlotId.value = 'slot-1';
      controller.alarmSheetOpen.value = true;
      controller.saving.value = true;
    case '10-save-failed':
      controller.editingSlotId.value = 'slot-1';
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
    '02-all-off': () {
      final fixture = AlarmsFixture(
        slotsValue: StrapAlarmSlots(
          slots: [
            for (final slot in openPencilSlots.slots) slot.copyWith(enabled: false),
          ],
        ),
        readAt: openPencilNow,
      );
      final widget = _screen('02-all-off', fixture);
      fixture.settings.enabled.value = false;
      return widget;
    },
    '03-delete-all-confirm': () =>
        _screen('03-delete-all-confirm', _openPencilFixture()),
    '04-saved': () {
      final fixture = _openPencilFixture();
      fixture.settings.time.value = '06:45';
      return _screen('04-saved', fixture);
    },
    '05-empty': () =>
        _screen('05-empty', AlarmsFixture(slotsValue: noSlots, readAt: openPencilNow)),
    '06-reading': () {
      final fixture = AlarmsFixture(readGate: true)
        ..wakeCompleter = Completer();
      return _screen('06-reading', fixture);
    },
    '07-read-failed': () =>
        _screen('07-read-failed', AlarmsFixture(readError: StateError('read'))),
    '08-strap-offline': () => _screen(
      '08-strap-offline',
      AlarmsFixture(bandState: unlinked, slotsValue: openPencilSlots, readAt: openPencilNow),
    ),
    '09-saving': () => _savingScreen('09-saving', _openPencilFixture()),
    '10-save-failed': () => _screen('10-save-failed', _openPencilFixture()),
  }, beforeCapture: _beforeCapture);
}
