import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/modules/health_metrics/views/distance_copy.dart';

import '../../../../support/display_prefs.dart';

void main() {
  tearDown(Get.reset);

  test('distances read in kilometres and miles', () {
    expect(DistanceCopy.km(4.2), '4.2 km');
    expect(DistanceCopy.routeLine(4.2), '4.2 km \u00b7 route');
  });

  test('an imperial choice draws miles', () async {
    await chooseDisplayPrefs(units: 'imperial');

    expect(DistanceCopy.km(4.2), '2.6 mi');
    expect(DistanceCopy.routeLine(4.2), '2.6 mi \u00b7 route');
  });
}
