import 'package:heliolytics/app/core/day_key.dart';

/// Whole years from [birthDate] to [dayKey], or null when the birth date is
/// after the day.
int? ageYearsOn(DateTime birthDate, String dayKey) {
  final today = dayKeyToDate(dayKey);
  var age = today.year - birthDate.year;
  final beforeBirthday =
      today.month < birthDate.month ||
      (today.month == birthDate.month && today.day < birthDate.day);
  if (beforeBirthday) age -= 1;
  return age < 0 ? null : age;
}
