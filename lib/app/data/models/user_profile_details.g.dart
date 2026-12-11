// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_profile_details.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

UserProfileDetails _$UserProfileDetailsFromJson(Map<String, dynamic> json) =>
    UserProfileDetails(
      name: json['name'] as String?,
      birthDate: _birthDateFromJson(json['birthDate'] as String?),
      sex: json['sex'] as String?,
      heightCm: (json['heightCm'] as num?)?.toDouble(),
      weightKg: (json['weightKg'] as num?)?.toDouble(),
      units: json['units'] as String?,
      timeFormat: json['timeFormat'] as String?,
      weekStart: json['weekStart'] as String?,
      activityLevel: json['activityLevel'] as String?,
      onBetaBlockers: json['onBetaBlockers'] as bool?,
      pregnant: json['pregnant'] as bool?,
      sleepNeedMin: (json['sleepNeedMin'] as num?)?.toInt(),
      sleepNeedSource: json['sleepNeedSource'] as String?,
      sleepNeedAgeRangeMin: (json['sleepNeedAgeRangeMin'] as num?)?.toInt(),
      sleepNeedAgeRangeMax: (json['sleepNeedAgeRangeMax'] as num?)?.toInt(),
    );

Map<String, dynamic> _$UserProfileDetailsToJson(UserProfileDetails instance) =>
    <String, dynamic>{
      'name': ?instance.name,
      'birthDate': ?_birthDateToJson(instance.birthDate),
      'sex': ?instance.sex,
      'heightCm': ?instance.heightCm,
      'weightKg': ?instance.weightKg,
      'units': ?instance.units,
      'timeFormat': ?instance.timeFormat,
      'weekStart': ?instance.weekStart,
      'activityLevel': ?instance.activityLevel,
      'onBetaBlockers': ?instance.onBetaBlockers,
      'pregnant': ?instance.pregnant,
      'sleepNeedMin': ?instance.sleepNeedMin,
      'sleepNeedSource': ?instance.sleepNeedSource,
      'sleepNeedAgeRangeMin': ?instance.sleepNeedAgeRangeMin,
      'sleepNeedAgeRangeMax': ?instance.sleepNeedAgeRangeMax,
    };
