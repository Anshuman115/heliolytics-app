import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';

part 'user_profile_details.g.dart';

/// `GET /api/profile`: the fields the profile screens edit plus the settings
/// fields read beside them. The server always sends every key, with an
/// explicit null for a field the profile has not set; a profile never saved
/// is all nulls. A key left out also reads as null.
@JsonSerializable()
class UserProfileDetails {
  const UserProfileDetails({
    this.name,
    this.birthDate,
    this.sex,
    this.heightCm,
    this.weightKg,
    this.units,
    this.timeFormat,
    this.weekStart,
    this.activityLevel,
    this.onBetaBlockers,
    this.pregnant,
    this.sleepNeedMin,
    this.sleepNeedSource,
    this.sleepNeedAgeRangeMin,
    this.sleepNeedAgeRangeMax,
  });

  final String? name;

  /// Date only, carried as UTC midnight.
  @JsonKey(fromJson: _birthDateFromJson, toJson: _birthDateToJson)
  final DateTime? birthDate;

  final String? sex;
  final double? heightCm;
  final double? weightKg;

  /// `metric` or `imperial`.
  final String? units;

  /// `24h` or `12h`.
  final String? timeFormat;

  /// `monday`, `sunday` or `saturday`.
  final String? weekStart;

  /// `none`, `light`, `low`, `mid` or `high`.
  final String? activityLevel;
  final bool? onBetaBlockers;
  final bool? pregnant;
  final int? sleepNeedMin;
  final String? sleepNeedSource;

  /// The age guideline beside the age on the need-from-age sheet, in
  /// minutes. Null until the server sends it.
  final int? sleepNeedAgeRangeMin;
  final int? sleepNeedAgeRangeMax;

  /// The five fields the profile write sends.
  UserProfile get profile => UserProfile(
    name: name,
    birthDate: birthDate,
    sex: sex,
    heightCm: heightCm,
    weightKg: weightKg,
  );

  factory UserProfileDetails.fromJson(Map<String, dynamic> json) =>
      _$UserProfileDetailsFromJson(json);

  Map<String, dynamic> toJson() => _$UserProfileDetailsToJson(this);
}

DateTime? _birthDateFromJson(String? raw) =>
    raw == null ? null : dayKeyToDate(raw);

String? _birthDateToJson(DateTime? date) =>
    date == null ? null : dayKeyFor(date);
