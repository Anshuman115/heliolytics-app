import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/user_profile_details.dart';

Map<String, dynamic> _detailsJson() => {
  'name': 'Anshuman',
  'birthDate': '1990-04-12',
  'sex': 'male',
  'heightCm': 178.0,
  'weightKg': 74.0,
  'units': 'metric',
  'timeFormat': '24h',
  'weekStart': 'monday',
  'activityLevel': 'mid',
  'onBetaBlockers': false,
  'pregnant': false,
  'sleepNeedMin': 480,
  'sleepNeedSource': 'profile',
  'sleepNeedAgeRangeMin': 420,
  'sleepNeedAgeRangeMax': 540,
};

void main() {
  test('UserProfileDetails round trips every key', () {
    final json = _detailsJson();
    expect(UserProfileDetails.fromJson(json).toJson(), json);
  });

  test('the birth date stays a date-only value', () {
    final details = UserProfileDetails.fromJson(_detailsJson());
    expect(details.birthDate, DateTime.utc(1990, 4, 12));
    expect(details.toJson()['birthDate'], '1990-04-12');
  });

  test('a served empty profile is all explicit nulls and round trips', () {
    final served = {for (final key in _detailsJson().keys) key: null};
    final details = UserProfileDetails.fromJson(served);

    expect(details.toJson(), served);
    expect(details.profile.name, isNull);
  });

  test('an empty profile leaves every field null', () {
    final details = UserProfileDetails.fromJson(const {});

    expect(details.name, isNull);
    expect(details.birthDate, isNull);
    expect(details.heightCm, isNull);
    expect(details.units, isNull);
    expect(details.sleepNeedMin, isNull);
    expect(details.profile.name, isNull);
    expect(details.profile.heightCm, isNull);
  });

  test('the profile getter carries the five write fields', () {
    final profile = UserProfileDetails.fromJson(_detailsJson()).profile;

    expect(profile.name, 'Anshuman');
    expect(profile.birthDate, DateTime.utc(1990, 4, 12));
    expect(profile.sex, 'male');
    expect(profile.heightCm, 178);
    expect(profile.weightKg, 74);
  });
}
