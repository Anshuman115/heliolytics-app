// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/data/models/sport.dart';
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
    '04-family-expanded': () =>
        _screen(SportChooserFixture.expanded(SportFamily.distance)),
    '05-change-sport': () => _screen(SportChooserFixture.change()),
    '06-loading': () => _screen(SportChooserFixture.loading()),
    '07-failed': () => _screen(SportChooserFixture.failed()),
    '08-offline': () => _screen(SportChooserFixture.offline()),
    '09-cardio-expanded': () =>
        _screen(SportChooserFixture.expanded(SportFamily.indoorCardio)),
    '10-strength-expanded': () =>
        _screen(SportChooserFixture.expanded(SportFamily.strengthIntervals)),
    '11-mind-expanded': () =>
        _screen(SportChooserFixture.expanded(SportFamily.mindBody)),
    '12-games-expanded': () =>
        _screen(SportChooserFixture.expanded(SportFamily.games)),
    '13-other-expanded': () =>
        _screen(SportChooserFixture.expanded(SportFamily.other)),
  });
}
