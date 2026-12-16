// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/phone_alert_options.dart';
import 'package:heliolytics/app/modules/phone_alert_options/controllers/phone_alert_options_controller.dart';
import 'package:heliolytics/app/modules/phone_alert_options/views/buzz_patterns_view.dart';
import 'package:heliolytics/app/modules/phone_alert_options/views/call_buzz_view.dart';
import 'package:heliolytics/app/modules/phone_alert_options/views/phone_alert_options_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../phone_alert_options_test_support.dart';

Widget _options(PhoneAlertFixture fixture) {
  fixture.put();
  return const PhoneAlertOptionsView();
}

Widget _callBuzz(PhoneAlertFixture fixture) {
  fixture.put();
  return const CallBuzzView();
}

Widget _patterns(PhoneAlertFixture fixture) {
  fixture.put();
  return const BuzzPatternsView();
}

void main() {
  setUpAll(registerPhoneAlertFallbacks);

  Future<void> beforeCapture(WidgetTester tester, String stem) async {
    if (stem == '07-saved' || stem == '09-save-failed') {
      await Get.find<PhoneAlertOptionsController>().save();
      await tester.pumpAndSettle();
    }
  }

  screenCaptureTests('strap/phone-alert-options', {
    '00-quiet-hours-off': () => _options(
      PhoneAlertFixture(optionsState: phoneAlertOptions(quietOn: false)),
    ),
    '01-quiet-hours-set': () => _options(PhoneAlertFixture()),
    '02-calls-too': () => _options(
      PhoneAlertFixture(optionsState: phoneAlertOptions(callsToo: true)),
    ),
    '03-call-buzz-length': () => _callBuzz(PhoneAlertFixture()),
    '04-preset-patterns': () => _patterns(PhoneAlertFixture()),
    '05-same-start-and-end': () => _options(
      PhoneAlertFixture(
        optionsState: phoneAlertOptions(from: '22:30', to: '22:30'),
      ),
    ),
    '06-phone-access-blocked': () =>
        _callBuzz(PhoneAlertFixture(blocked: true)),
    '07-saved': () => _options(PhoneAlertFixture()),
    '08-offline': () => _options(PhoneAlertFixture(offline: true)),
    '09-save-failed': () => _options(PhoneAlertFixture(saveFails: true)),
    '10-loading': () {
      final fixture = PhoneAlertFixture();
      fixture.loadGate = Completer<PhoneAlertOptions>();
      return _options(fixture);
    },
  }, beforeCapture: beforeCapture);
}
