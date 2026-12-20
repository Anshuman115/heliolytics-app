// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'day_notes.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

DayNotes _$DayNotesFromJson(Map<String, dynamic> json) => DayNotes(
  dayKey: json['dayKey'] as String,
  notes:
      (json['notes'] as Map<String, dynamic>?)?.map(
        (k, e) => MapEntry(k, e as String),
      ) ??
      const {},
);

Map<String, dynamic> _$DayNotesToJson(DayNotes instance) => <String, dynamic>{
  'dayKey': instance.dayKey,
  'notes': instance.notes,
};
