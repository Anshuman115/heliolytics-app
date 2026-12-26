// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/modules/settings_hub/views/settings_hub_view.dart';

import '../../../support/large_text.dart';
import '../settings_hub_test_support.dart';

Widget _page(SettingsHubFixture fixture) {
  fixture.put();
  return const SettingsHubView();
}

final Map<String, Widget Function()> settingsHubPages = {
  'list': () => _page(SettingsHubFixture.list()),
  'loading': () => _page(SettingsHubFixture.loading()),
  'warning': () => _page(SettingsHubFixture.warning()),
  'offline': () => _page(SettingsHubFixture.offline()),
};

void main() => largeTextTests(settingsHubPages);
