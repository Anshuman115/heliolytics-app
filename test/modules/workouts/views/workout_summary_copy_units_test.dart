import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/modules/workouts/views/workout_summary_copy.dart';

import '../../../support/display_prefs.dart';

void main() {
  tearDown(Get.reset);

  test('the hero distance reads in metric by default', () {
    expect(WorkoutSummaryCopy.distanceKm(8200), '8.2');
  });

  test('a heart rate change keeps the sign of the change', () {
    expect(WorkoutSummaryCopy.dropValue(60 - 70), '+10');
    expect(WorkoutSummaryCopy.dropValue(70 - 60), '\u221210');
    expect(WorkoutSummaryCopy.dropValue(0), '0');
  });

  test('a comparison names its direction', () {
    expect(WorkoutSummaryCopy.paceDelta(-9), '0:09 faster');
    expect(WorkoutSummaryCopy.paceDelta(9), '0:09 slower');
    expect(WorkoutSummaryCopy.paceDelta(0), 'same');
    expect(WorkoutSummaryCopy.heartRateDelta(-4), '4 lower');
    expect(WorkoutSummaryCopy.heartRateDelta(4), '4 higher');
    expect(WorkoutSummaryCopy.heartRateDelta(0), 'same');
  });

  test('an imperial choice converts the hero distance', () async {
    await chooseDisplayPrefs(units: 'imperial');

    expect(WorkoutSummaryCopy.distanceKm(8200), '5.1');
  });
}
