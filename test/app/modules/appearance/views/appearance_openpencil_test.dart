import 'package:flutter/widgets.dart';

import 'package:heliolytics/app/modules/appearance/views/appearance_view.dart';

import '../../../core/support/screen_harness.dart';
import '../appearance_test_support.dart';

Widget _screen(AppearanceFixture fixture) {
  fixture.put();
  return const AppearanceView();
}

void main() {
  screenCaptureTests('you-settings/appearance', {
    '00-dot-or-plain-numbers': () => _screen(AppearanceFixture.numbers()),
    '01-theme-auto-light-dark': () => _screen(AppearanceFixture.themeDark()),
    '02-saved': () => _screen(AppearanceFixture.saved()),
  });
}
