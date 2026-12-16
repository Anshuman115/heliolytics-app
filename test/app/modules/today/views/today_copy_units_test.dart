import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/modules/today/views/today_copy.dart';

import '../../../../support/display_prefs.dart';

void main() {
  tearDown(Get.reset);

  test('a workout distance reads in kilometres by default', () {
    expect(TodayCopy.distance(6000), '6.0 km');
    expect(TodayCopy.distance(12400), '12 km');
  });

  test('an imperial choice reads the same distance in miles', () async {
    await chooseDisplayPrefs(units: 'imperial');

    expect(TodayCopy.distance(6000), '3.7 mi');
    expect(TodayCopy.distance(21000), '13 mi');
  });
}
