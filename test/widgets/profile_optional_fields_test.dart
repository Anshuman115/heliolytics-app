import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/core/day_key.dart';

void main() {
  test('an empty profile sends every nullable key', () {
    final wire = const UserProfile().toWireJson();
    expect(wire.keys.toSet(), {
      'name',
      'birthDate',
      'sex',
      'heightCm',
      'weightKg',
    });
    expect(wire.values.every((v) => v == null), isTrue);
  });


  test('a valid birth date round-trips as a date-only string', () {
    final wire = UserProfile(
      birthDate: dayKeyToDate('1995-04-12'),
    ).toWireJson();
    expect(wire['birthDate'], '1995-04-12');
    expect(UserProfile.fromJson(wire).birthDate, DateTime.utc(1995, 4, 12));
  });
}
