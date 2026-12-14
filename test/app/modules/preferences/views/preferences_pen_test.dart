import 'package:flutter/widgets.dart';

import 'package:heliolytics/app/modules/preferences/views/preferences_view.dart';

import '../../../core/support/screen_harness.dart';
import '../preferences_test_support.dart';

Widget _screen(PreferencesFixture fixture) {
  fixture.put();
  return const PreferencesView();
}

void main() {
  screenCaptureTests('you-settings/preferences', {
    '00-units-metric': () => _screen(PreferencesFixture.unitsMetric()),
    '01-units-imperial': () => _screen(PreferencesFixture.unitsImperial()),
    '02-time-12-or-24-hour': () => _screen(PreferencesFixture.time()),
    '03-week-start': () => _screen(PreferencesFixture.week()),
    '04-saved': () => _screen(PreferencesFixture.saved()),
    '05-save-failed': () => _screen(PreferencesFixture.saveFailed()),
    '06-loading': () => _screen(PreferencesFixture.loading()),
    '07-offline': () => _screen(PreferencesFixture.offline()),
    '08-load-failed': () => _screen(PreferencesFixture.loadFailed()),
  });
}
