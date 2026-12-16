import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/modules/health_metrics/views/distance_copy.dart';

import '../../../../support/display_prefs.dart';

void main() {
  tearDown(Get.reset);

  test('distances and the stride height read in kilometres and centimetres', () {
    expect(DistanceCopy.km(4.2), '4.2 km');
    expect(DistanceCopy.routeLine(4.2), '4.2 km \u00b7 route');
    expect(DistanceCopy.estimatedValue(7.9), '\u22487.9');
    expect(DistanceCopy.strideFrom(178), 'Stride from your 178 cm');
  });

  test('an imperial choice draws miles and feet and inches', () async {
    await chooseDisplayPrefs(units: 'imperial');

    expect(DistanceCopy.km(4.2), '2.6 mi');
    expect(DistanceCopy.routeLine(4.2), '2.6 mi \u00b7 route');
    expect(DistanceCopy.estimatedValue(7.9), '\u22484.9');
    expect(DistanceCopy.strideFrom(178), 'Stride from your 5\u203210\u2033');
  });
}
