import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/modules/goals/views/goals_and_bests_copy.dart';

import '../../../../support/display_prefs.dart';

void main() {
  tearDown(Get.reset);

  test('a best distance and weight read in metric by default', () {
    expect(GoalsAndBestsCopy.bestValue(8200, 'm'), '8.2 km');
    expect(GoalsAndBestsCopy.bestValue(80, 'kg'), '80 kg');
  });

  test('an imperial choice draws miles and pounds', () async {
    await chooseDisplayPrefs(units: 'imperial');

    expect(GoalsAndBestsCopy.bestValue(8200, 'm'), '5.1 mi');
    expect(GoalsAndBestsCopy.bestValue(80, 'kg'), '176 lb');
  });
}
