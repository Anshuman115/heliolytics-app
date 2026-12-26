import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/data/models/json_converters.dart';

part 'ai_chat.g.dart';

/// One past chat, named after its first question.
@JsonSerializable()
class AiChatSummary {
  const AiChatSummary({
    required this.id,
    required this.title,
    required this.updatedAt,
  });

  final String id;
  final String title;
  @UtcDateTimeConverter()
  final DateTime updatedAt;

  factory AiChatSummary.fromJson(Map<String, dynamic> json) =>
      _$AiChatSummaryFromJson(json);

  Map<String, dynamic> toJson() => _$AiChatSummaryToJson(this);
}

/// A chat with every question and answer, oldest first.
@JsonSerializable()
class AiChat {
  const AiChat({required this.id, required this.title, required this.messages});

  final String id;
  final String title;
  final List<AiMessage> messages;

  factory AiChat.fromJson(Map<String, dynamic> json) => _$AiChatFromJson(json);

  Map<String, dynamic> toJson() => _$AiChatToJson(this);
}

enum AiRole { user, assistant }

enum AiMessageStatus { running, done, stopped, failed }

/// One question or answer.
@JsonSerializable()
class AiMessage {
  const AiMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.status,
    required this.sources,
    required this.createdAt,
    this.error,
  });

  final String id;
  final AiRole role;
  final String text;
  final AiMessageStatus status;

  /// Why a failed answer failed, one of the server's `ai_*` codes.
  final String? error;

  /// The data the answer read, in the order it read it.
  final List<AiSource> sources;
  @UtcDateTimeConverter()
  final DateTime createdAt;

  bool get isQuestion => role == AiRole.user;
  bool get running => status == AiMessageStatus.running;

  AiMessage withText(String value) => AiMessage(
    id: id,
    role: role,
    text: value,
    status: status,
    sources: sources,
    createdAt: createdAt,
    error: error,
  );

  factory AiMessage.fromJson(Map<String, dynamic> json) =>
      _$AiMessageFromJson(json);

  Map<String, dynamic> toJson() => _$AiMessageToJson(this);
}

/// Data an answer read: [label] says what and for which days. [kind] stays the
/// server's text, so a newer server's kind is still shown.
@JsonSerializable()
class AiSource {
  const AiSource({
    required this.kind,
    required this.label,
    this.metric,
    this.from,
    this.to,
    this.id,
  });

  final String kind;
  final String label;
  final String? metric;

  /// The first and last day read, as day keys.
  final String? from;
  final String? to;

  /// The workout's id.
  final String? id;

  factory AiSource.fromJson(Map<String, dynamic> json) =>
      _$AiSourceFromJson(json);

  Map<String, dynamic> toJson() => _$AiSourceToJson(this);
}

/// The server took a question and writes [answerId] in the background.
@JsonSerializable()
class AiAsked {
  const AiAsked({
    required this.chatId,
    required this.questionId,
    required this.answerId,
  });

  final String chatId;
  final String questionId;
  final String answerId;

  factory AiAsked.fromJson(Map<String, dynamic> json) =>
      _$AiAskedFromJson(json);

  Map<String, dynamic> toJson() => _$AiAskedToJson(this);
}
