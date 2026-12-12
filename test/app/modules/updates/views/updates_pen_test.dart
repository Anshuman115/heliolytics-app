// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/modules/updates/views/updates_view.dart';

import '../../../core/support/screen_harness.dart';
import '../updates_test_support.dart';
import '../updates_view_support.dart';

Widget _screen(String stem) {
  UpdatesViewFixture.build(stem).put();
  return const UpdatesView();
}

void main() {
  setUpAll(() {
    registerFallbackValue(release());
    registerFallbackValue(capability());
  });

  screenCaptureTests('you-settings/updates', {
    for (final stem in updatesViewStems) stem: () => _screen(stem),
  });
}
