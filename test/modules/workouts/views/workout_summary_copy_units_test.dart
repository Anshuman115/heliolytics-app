import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/modules/workouts/views/workout_summary_copy.dart';

import '../../../support/display_prefs.dart';

void main() {
  tearDown(Get.reset);

  test('the hero distance reads in metric by default', () {
    expect(WorkoutSummaryCopy.distanceKm(8200), '8.2');
  });

  test('an imperial choice converts the hero distance', () async {
    await chooseDisplayPrefs(units: 'imperial');

    expect(WorkoutSummaryCopy.distanceKm(8200), '5.1');
  });
}
