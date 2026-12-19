import 'package:flutter/widgets.dart';

import 'package:heliolytics/app/modules/settings_hub/views/settings_hub_view.dart';

import '../../../core/support/screen_harness.dart';
import '../settings_hub_test_support.dart';

Widget _screen(SettingsHubFixture fixture) {
  fixture.put();
  return const SettingsHubView();
}

void main() {
  screenCaptureTests('you-settings/settings-hub', {
    '00-list': () => _screen(SettingsHubFixture.list()),
    '01-warning': () => _screen(SettingsHubFixture.warning()),
    '02-loading': () => _screen(SettingsHubFixture.loading()),
    '03-offline': () => _screen(SettingsHubFixture.offline()),
    '04-list-with-data-dump': () => _screen(SettingsHubFixture.list()),
    '05-heart-rate-zones': () => _screen(SettingsHubFixture.list()),
  });
}
