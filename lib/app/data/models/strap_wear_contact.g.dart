// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'strap_wear_contact.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

StrapWearContact _$StrapWearContactFromJson(Map<String, dynamic> json) =>
    StrapWearContact(
      contactScore: (json['contactScore'] as num?)?.toInt(),
      weakSince: _$JsonConverterFromJson<String, DateTime>(
        json['weakSince'],
        const UtcDateTimeConverter().fromJson,
      ),
      reminderEnabled: json['reminderEnabled'] as bool?,
      reminderBuzzedAt: _$JsonConverterFromJson<String, DateTime>(
        json['reminderBuzzedAt'],
        const UtcDateTimeConverter().fromJson,
      ),
    );

Map<String, dynamic> _$StrapWearContactToJson(StrapWearContact instance) =>
    <String, dynamic>{
      'contactScore': ?instance.contactScore,
      'weakSince': ?_$JsonConverterToJson<String, DateTime>(
        instance.weakSince,
        const UtcDateTimeConverter().toJson,
      ),
      'reminderEnabled': ?instance.reminderEnabled,
      'reminderBuzzedAt': ?_$JsonConverterToJson<String, DateTime>(
        instance.reminderBuzzedAt,
        const UtcDateTimeConverter().toJson,
      ),
    };

Value? _$JsonConverterFromJson<Json, Value>(
  Object? json,
  Value? Function(Json json) fromJson,
) => json == null ? null : fromJson(json as Json);

Json? _$JsonConverterToJson<Json, Value>(
  Value? value,
  Json? Function(Value value) toJson,
) => value == null ? null : toJson(value);
