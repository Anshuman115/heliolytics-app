// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/modules/strap_off_body/views/strap_off_body_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../strap_off_body_test_support.dart';

final Map<String, OffBodyFixture> _fixtures = {};

Widget _screen(String stem, OffBodyFixture fixture) {
  _fixtures[stem] = fixture;
  fixture.put();
  return const StrapOffBodyView();
}

Widget _lockScreen(String stem, OffBodyFixture fixture) {
  _fixtures[stem] = fixture;
  return StrapOffBodyLockView(controller: fixture.controller);
}

Future<void> _beforeCapture(WidgetTester tester, String stem) async {
  final fixture = _fixtures[stem];
  if (fixture == null) return;
  switch (stem) {
    case '05-saving':
      fixture.controller.saving.value = true;
    case '06-saved':
      fixture.controller.saved.value = true;
    case '07-save-failed':
      fixture.controller.saveFailed.value = true;
    default:
      break;
  }
  await tester.pumpAndSettle();
}

void main() {
  screenCaptureTests('strap/off-body-reminder', {
    '00-on': () => _screen('00-on', OffBodyFixture()),
    '01-off': () => _screen(
      '01-off',
      OffBodyFixture(reminderValue: onReminder.copyWith(buzz: false)),
    ),
    '02-phone-shows-strap-is-off': () => _lockScreen(
      '02-phone-shows-strap-is-off',
      OffBodyFixture(now: DateTime.utc(2026, 11, 30, 16, 12)),
    ),
    '03-strap-offline': () =>
        _screen('03-strap-offline', OffBodyFixture(bandState: unlinked)),
    '04-phone-note-blocked': () =>
        _screen('04-phone-note-blocked', OffBodyFixture(notesOn: false)),
    '05-saving': () => _screen('05-saving', OffBodyFixture()),
    '06-saved': () => _screen('06-saved', OffBodyFixture()),
    '07-save-failed': () => _screen('07-save-failed', OffBodyFixture()),
  }, beforeCapture: _beforeCapture);
}
