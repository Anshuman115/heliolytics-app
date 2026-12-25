import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/utils/age.dart';

void main() {
  test('the age counts a birthday today and the day before', () {
    final birthDate = DateTime.utc(1992, 12, 11);

    expect(ageYearsOn(birthDate, '2026-12-11'), 34);
    expect(ageYearsOn(birthDate, '2026-12-10'), 33);
    expect(ageYearsOn(birthDate, '2026-12-12'), 34);
    expect(ageYearsOn(birthDate, '1992-12-10'), isNull);
  });
}
