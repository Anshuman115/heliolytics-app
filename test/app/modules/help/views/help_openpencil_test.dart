// ignore_for_file: deprecated_member_use

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/modules/help/controllers/help_controller.dart';

import 'package:heliolytics/app/modules/help/views/help_view.dart';

import '../../../core/support/screen_harness.dart';
import '../help_view_support.dart';

HelpViewFixture? _lastFixture;

Widget _screen(HelpViewFixture fixture) {
  _lastFixture = fixture;
  fixture.put();
  return const HelpView();
}

void main() {
  screenCaptureTests(
    'you-settings/help',
    {
      '00-read-the-dots': () => _screen(HelpViewFixture.dots()),
      '01-faq-list': () => _screen(HelpViewFixture.faq()),
      '02-an-answer': () => _screen(HelpViewFixture.answer()),
      '03-feedback-sent': () => _screen(HelpViewFixture.form()),
      '04-feedback-form': () => _screen(HelpViewFixture.form()),
      '05-send-failed': () => _screen(HelpViewFixture.form()),
    },
    beforeCapture: (tester, stem) async {
      if (stem == '03-feedback-sent') {
        await Get.find<HelpController>().send();
        await tester.pumpAndSettle();
      } else if (stem == '05-send-failed') {
        final fixture = _lastFixture;
        if (fixture != null) {
          when(
            () => fixture.feedback.submit(any()),
          ).thenAnswer((_) async => throw StateError('no link'));
        }
        await Get.find<HelpController>().send();
        await tester.pumpAndSettle();
      }
    },
  );
}
