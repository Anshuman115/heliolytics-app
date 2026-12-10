import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/day_key.dart';

class UserProfile {
  const UserProfile({
    this.name,
    this.birthDate,
    this.sex,
    this.heightCm,
    this.weightKg,
  });

  static const String male = 'male';
  static const String female = 'female';
  static const sexFieldLabel = 'Sex for the training-load formula';
  static const sexOptions = [
    (label: 'Not set', value: null),
    (label: 'Male', value: male),
    (label: 'Female', value: female),
  ];

  static String sexLabel(String? value) =>
      sexOptions.firstWhere((option) => option.value == value,
        orElse: () => sexOptions.first).label;

  final String? name;

  /// Calendar date with no time component; parsed dates use a UTC carrier.
  final DateTime? birthDate;

  /// [male], [female] or null. Never guessed from a name.
  final String? sex;
  final double? heightCm;
  final double? weightKg;

  /// Full-replacement C3 payload: every key present, nulls explicit.
  Map<String, dynamic> toWireJson() => {
    'name': name,
    'birthDate': birthDate == null ? null : dayKeyFor(birthDate!),
    'sex': sex,
    'heightCm': heightCm,
    'weightKg': weightKg,
  };


  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
    name: j['name'] as String?,
    birthDate: j['birthDate'] is String
        ? dayKeyToDate(j['birthDate'] as String)
        : null,
    sex: _sex(j['sex']),
    heightCm: (j['heightCm'] as num?)?.toDouble(),
    weightKg: (j['weightKg'] as num?)?.toDouble(),
  );

}

String? _sex(Object? raw) {
  if (raw == UserProfile.male) return UserProfile.male;
  if (raw == UserProfile.female) return UserProfile.female;
  return null;
}


/// Longest accepted profile name, in code units.
const int profileNameMaxLength = 100;

/// Why a profile field's text cannot be saved. The screen supplies its copy.
enum ProfileFieldIssue {
  nameTooLong,
  nameControlCharacters,
  birthDateFormat,
  birthDateBefore1900,
  birthDateFuture,
  heightRange,
  weightRange,
}

final RegExp _controlCharacters = RegExp(r'[\u0000-\u001F\u007F]');

ProfileFieldIssue? nameIssue(String raw) {
  final name = raw.trim();
  if (name.codeUnits.length > profileNameMaxLength) {
    return ProfileFieldIssue.nameTooLong;
  }
  if (_controlCharacters.hasMatch(name)) {
    return ProfileFieldIssue.nameControlCharacters;
  }
  return null;
}

ProfileFieldIssue? birthDateIssue(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return null;
  final DateTime date;
  try {
    date = dayKeyToDate(value);
  } on FormatException {
    return ProfileFieldIssue.birthDateFormat;
  }
  final earliest = DateTime.utc(1900, 1, 1);
  if (!date.isAfter(earliest)) return ProfileFieldIssue.birthDateBefore1900;
  if (date.isAfter(istToday())) return ProfileFieldIssue.birthDateFuture;
  return null;
}

ProfileFieldIssue? heightIssue(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return null;
  final height = double.tryParse(value);
  if (height == null || !height.isFinite || height < 50 || height > 250) {
    return ProfileFieldIssue.heightRange;
  }
  return null;
}

ProfileFieldIssue? weightIssue(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return null;
  final weight = double.tryParse(value);
  if (weight == null || !weight.isFinite || weight < 20 || weight > 300) {
    return ProfileFieldIssue.weightRange;
  }
  return null;
}

String? birthDateError(String raw) => switch (birthDateIssue(raw)) {
  null => null,
  ProfileFieldIssue.birthDateFormat => 'Enter the date as YYYY-MM-DD.',
  ProfileFieldIssue.birthDateBefore1900 => 'Enter a date after 1900-01-01.',
  ProfileFieldIssue.birthDateFuture =>
    'The birth date cannot be in the future.',
  _ => null,
};
