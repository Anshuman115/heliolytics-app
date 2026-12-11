// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/sleep_plan/views/wind_down_reminder_view.dart';

import '../../../core/support/screen_harness.dart';
import 'wind_down_test_support.dart';

Widget _screen(WindDownFixture fixture) {
  fixture.put();
  return const WindDownReminderView();
}

void main() {
  screenCaptureTests('sleep/wind-down-reminder', {
    '00-off': () => _screen(WindDownFixture.off()),
    '01-on-45-min-before-bed': () => _screen(WindDownFixture.on()),
    '02-pattern-chosen': () => _screen(WindDownFixture.patternChosen()),
    '03-notification-permission-missing': () => _screen(
      WindDownFixture.blocked(),
    ),
    '04-strap-disconnected': () => _screen(WindDownFixture.disconnected()),
    '05-saved': () => _screen(WindDownFixture.saved()),
  });
}
