// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/workouts/views/sport_chooser_view.dart';

import '../../../core/support/screen_harness.dart';
import '../support/sport_chooser_fixture.dart';

Widget _screen(SportChooserFixture fixture) {
  fixture.put();
  return const SportChooserView();
}

void main() {
  screenCaptureTests('workouts/sport-chooser', {
    '00-default': () => _screen(SportChooserFixture.usual()),
    '01-search-typing': () => _screen(SportChooserFixture.search()),
    '02-no-results': () => _screen(SportChooserFixture.noResults()),
    '03-new-user': () => _screen(SportChooserFixture.newUser()),
  });
}
