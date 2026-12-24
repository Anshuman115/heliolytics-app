import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/modules/workouts/controllers/sport_chooser_controller.dart';
import 'package:heliolytics/modules/workouts/views/ready_copy.dart';
import 'package:heliolytics/modules/workouts/views/sport_usual_card.dart';

import '../../../support/display_prefs.dart';
import '../support/ready_fixture.dart';

void main() {
  setUpAll(registerReadyFallbacks);
  tearDown(Get.reset);

  test('ready and the chooser show the last run in miles', () async {
    await chooseDisplayPrefs(units: 'imperial');
    final run = readyWorkout(
      sportId: 'run',
      startedAt: DateTime.utc(2026, 12, 9, 2),
      durationSec: 2700,
      distanceM: 8000,
    );
    final controller = ReadyHarness().controller(sport: sportById('run'));
    controller.lastWorkout.value = run;

    expect(
      ReadyCopy.figureValue(LastTimeFigure.distance, controller),
      '5.0 mi',
    );
    expect(ReadyCopy.figureValue(LastTimeFigure.pace, controller), '9:04');
    expect(
      usualLine(SportUsual(sport: sportById('run')!, last: run, count: 1)),
      'Wed \u00b7 5.0 mi in 45:00',
    );
  });
}
