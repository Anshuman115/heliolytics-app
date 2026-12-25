import 'package:flutter/widgets.dart';

import 'package:heliolytics/modules/help/views/help_view.dart';

import '../../../core/support/screen_harness.dart';
import '../help_view_support.dart';

Widget _screen(HelpViewFixture fixture) {
  fixture.put();
  return const HelpView();
}

void main() {
  screenCaptureTests('you-settings/help', {
    '00-read-the-dots': () => _screen(HelpViewFixture.dots()),
    '01-faq-list': () => _screen(HelpViewFixture.faq()),
    '02-an-answer': () => _screen(HelpViewFixture.answer()),
  });
}
