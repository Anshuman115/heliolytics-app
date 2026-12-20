import 'package:json_annotation/json_annotation.dart';

part 'feedback.g.dart';

/// What a feedback note is about, as the Help screen offers it.
enum FeedbackKind {
  @JsonValue('bug')
  bug,
  @JsonValue('idea')
  idea,
  @JsonValue('hello')
  hello,
}

/// `POST /api/feedback`: one note the Help screen sends to the server.
///
/// [log] carries the app log when the owner attached it; the note holds no
/// health data either way.
@JsonSerializable()
class FeedbackNote {
  const FeedbackNote({
    required this.kind,
    required this.text,
    required this.appVersion,
    this.log,
  });

  /// Whether the note reports a bug, suggests an idea, or says hello.
  final FeedbackKind kind;

  /// The note itself, as typed on the feedback form.
  final String text;

  /// The installed app version, such as `1.9.0`.
  final String appVersion;

  /// The attached app log; null when the owner sent no log.
  @JsonKey(includeIfNull: false)
  final String? log;

  factory FeedbackNote.fromJson(Map<String, dynamic> json) =>
      _$FeedbackNoteFromJson(json);

  Map<String, dynamic> toJson() => _$FeedbackNoteToJson(this);
}

/// `POST /api/feedback`: the server's answer to a sent [FeedbackNote].
@JsonSerializable()
class FeedbackReply {
  const FeedbackReply({required this.id, required this.received});

  /// The server's id for the note, such as `fb_01`.
  final String id;

  /// True when the server took the note in.
  final bool received;

  factory FeedbackReply.fromJson(Map<String, dynamic> json) =>
      _$FeedbackReplyFromJson(json);

  Map<String, dynamic> toJson() => _$FeedbackReplyToJson(this);
}
