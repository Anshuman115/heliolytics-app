// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'feedback.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

FeedbackNote _$FeedbackNoteFromJson(Map<String, dynamic> json) => FeedbackNote(
  kind: $enumDecode(_$FeedbackKindEnumMap, json['kind']),
  text: json['text'] as String,
  appVersion: json['appVersion'] as String,
  log: json['log'] as String?,
);

Map<String, dynamic> _$FeedbackNoteToJson(FeedbackNote instance) =>
    <String, dynamic>{
      'kind': _$FeedbackKindEnumMap[instance.kind]!,
      'text': instance.text,
      'appVersion': instance.appVersion,
      'log': ?instance.log,
    };

const _$FeedbackKindEnumMap = {
  FeedbackKind.bug: 'bug',
  FeedbackKind.idea: 'idea',
  FeedbackKind.hello: 'hello',
};

FeedbackReply _$FeedbackReplyFromJson(Map<String, dynamic> json) =>
    FeedbackReply(id: json['id'] as String, received: json['received'] as bool);

Map<String, dynamic> _$FeedbackReplyToJson(FeedbackReply instance) =>
    <String, dynamic>{'id': instance.id, 'received': instance.received};
