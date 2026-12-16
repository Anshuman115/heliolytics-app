import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/modules/you/views/you_copy.dart';

import '../../../../support/display_prefs.dart';

void main() {
  tearDown(Get.reset);

  test('the profile line reads in centimetres and kilograms by default', () {
    expect(
      YouCopy.identity(age: 34, heightCm: 178, weightKg: 72),
      '34 \u00b7 178 cm \u00b7 72 kg',
    );
  });

  test('an imperial choice draws feet, inches and pounds', () async {
    await chooseDisplayPrefs(units: 'imperial');

    expect(
      YouCopy.identity(age: 34, heightCm: 178, weightKg: 72),
      '34 \u00b7 5\u203210\u2033 \u00b7 159 lb',
    );
  });
}
