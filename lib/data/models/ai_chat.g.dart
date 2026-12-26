// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ai_chat.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AiChatSummary _$AiChatSummaryFromJson(Map<String, dynamic> json) =>
    AiChatSummary(
      id: json['id'] as String,
      title: json['title'] as String,
      updatedAt: const UtcDateTimeConverter().fromJson(
        json['updatedAt'] as String,
      ),
    );

Map<String, dynamic> _$AiChatSummaryToJson(AiChatSummary instance) =>
    <String, dynamic>{
      'id': instance.id,
      'title': instance.title,
      'updatedAt': const UtcDateTimeConverter().toJson(instance.updatedAt),
    };

AiChat _$AiChatFromJson(Map<String, dynamic> json) => AiChat(
  id: json['id'] as String,
  title: json['title'] as String,
  messages: (json['messages'] as List<dynamic>)
      .map((e) => AiMessage.fromJson(e as Map<String, dynamic>))
      .toList(),
);

Map<String, dynamic> _$AiChatToJson(AiChat instance) => <String, dynamic>{
  'id': instance.id,
  'title': instance.title,
  'messages': instance.messages.map((e) => e.toJson()).toList(),
};

AiMessage _$AiMessageFromJson(Map<String, dynamic> json) => AiMessage(
  id: json['id'] as String,
  role: $enumDecode(_$AiRoleEnumMap, json['role']),
  text: json['text'] as String,
  status: $enumDecode(_$AiMessageStatusEnumMap, json['status']),
  sources: (json['sources'] as List<dynamic>)
      .map((e) => AiSource.fromJson(e as Map<String, dynamic>))
      .toList(),
  createdAt: const UtcDateTimeConverter().fromJson(json['createdAt'] as String),
  error: json['error'] as String?,
);

Map<String, dynamic> _$AiMessageToJson(AiMessage instance) => <String, dynamic>{
  'id': instance.id,
  'role': _$AiRoleEnumMap[instance.role]!,
  'text': instance.text,
  'status': _$AiMessageStatusEnumMap[instance.status]!,
  'error': instance.error,
  'sources': instance.sources.map((e) => e.toJson()).toList(),
  'createdAt': const UtcDateTimeConverter().toJson(instance.createdAt),
};

const _$AiRoleEnumMap = {AiRole.user: 'user', AiRole.assistant: 'assistant'};

const _$AiMessageStatusEnumMap = {
  AiMessageStatus.running: 'running',
  AiMessageStatus.done: 'done',
  AiMessageStatus.stopped: 'stopped',
  AiMessageStatus.failed: 'failed',
};

AiSource _$AiSourceFromJson(Map<String, dynamic> json) => AiSource(
  kind: json['kind'] as String,
  label: json['label'] as String,
  metric: json['metric'] as String?,
  from: json['from'] as String?,
  to: json['to'] as String?,
  id: json['id'] as String?,
);

Map<String, dynamic> _$AiSourceToJson(AiSource instance) => <String, dynamic>{
  'kind': instance.kind,
  'label': instance.label,
  'metric': instance.metric,
  'from': instance.from,
  'to': instance.to,
  'id': instance.id,
};

AiAsked _$AiAskedFromJson(Map<String, dynamic> json) => AiAsked(
  chatId: json['chatId'] as String,
  questionId: json['questionId'] as String,
  answerId: json['answerId'] as String,
);

Map<String, dynamic> _$AiAskedToJson(AiAsked instance) => <String, dynamic>{
  'chatId': instance.chatId,
  'questionId': instance.questionId,
  'answerId': instance.answerId,
};
