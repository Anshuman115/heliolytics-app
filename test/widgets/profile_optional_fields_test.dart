import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/core/day_key.dart';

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


  test('birth date validation rejects rollover and future dates', () {
    expect(birthDateError('1995-04-12'), isNull);
    expect(birthDateError('2000-02-29'), isNull);
    expect(birthDateError('2026-02-30'), isNotNull);
    expect(birthDateError('2026-13-01'), isNotNull);
    expect(birthDateError('12-04-1995'), isNotNull);
    expect(birthDateError('1800-01-01'), isNotNull);
    final future = DateTime.now().add(const Duration(days: 2));
    expect(birthDateError(dayKeyFor(future)), isNotNull);
    expect(birthDateError(''), isNull);
  });

  test('a valid birth date round-trips as a date-only string', () {
    final wire = UserProfile(
      birthDate: dayKeyToDate('1995-04-12'),
    ).toWireJson();
    expect(wire['birthDate'], '1995-04-12');
    expect(UserProfile.fromJson(wire).birthDate, DateTime.utc(1995, 4, 12));
  });
}
