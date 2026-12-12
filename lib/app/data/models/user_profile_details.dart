import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';

part 'user_profile_details.g.dart';

/// `GET /api/profile`: the fields the profile screens edit plus the settings
/// fields read beside them. A field the server leaves out stays null.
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

  @JsonKey(includeIfNull: false)
  final String? name;

  /// Date only, carried as UTC midnight.
  @JsonKey(
    includeIfNull: false,
    fromJson: _birthDateFromJson,
    toJson: _birthDateToJson,
  )
  final DateTime? birthDate;

  @JsonKey(includeIfNull: false)
  final String? sex;
  @JsonKey(includeIfNull: false)
  final double? heightCm;
  @JsonKey(includeIfNull: false)
  final double? weightKg;

  /// `metric` or `imperial`.
  @JsonKey(includeIfNull: false)
  final String? units;

  /// `24h` or `12h`.
  @JsonKey(includeIfNull: false)
  final String? timeFormat;

  /// `monday`, `sunday` or `saturday`.
  @JsonKey(includeIfNull: false)
  final String? weekStart;

  /// `none`, `light`, `low`, `mid` or `high`.
  @JsonKey(includeIfNull: false)
  final String? activityLevel;
  @JsonKey(includeIfNull: false)
  final bool? onBetaBlockers;
  @JsonKey(includeIfNull: false)
  final bool? pregnant;
  @JsonKey(includeIfNull: false)
  final int? sleepNeedMin;
  @JsonKey(includeIfNull: false)
  final String? sleepNeedSource;

  /// The age guideline beside the age on the need-from-age sheet, in
  /// minutes. Null until the server sends it.
  @JsonKey(includeIfNull: false)
  final int? sleepNeedAgeRangeMin;
  @JsonKey(includeIfNull: false)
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
