import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/modules/workouts/views/workout_summary_copy.dart';

import '../../../../support/display_prefs.dart';

void main() {
  tearDown(Get.reset);

  test('the hero distance and lifted weight read in metric by default', () {
    expect(WorkoutSummaryCopy.distanceKm(8200), '8.2');
    expect(WorkoutSummaryCopy.liftedText(2400), '2,400');
    expect(
      WorkoutSummaryCopy.setsText(count: 3, reps: 8, kg: 60),
      '3 \u00d7 8 \u00b7 60 kg',
    );
  });

  test('an imperial choice converts the hero and the set weights', () async {
    await chooseDisplayPrefs(units: 'imperial');

    expect(WorkoutSummaryCopy.distanceKm(8200), '5.1');
    expect(WorkoutSummaryCopy.liftedText(2400), '5,291');
    expect(
      WorkoutSummaryCopy.setsText(count: 3, reps: 8, kg: 60),
      '3 \u00d7 8 \u00b7 132.3 lb',
    );
  });
}
