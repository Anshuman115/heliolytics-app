import 'dart:convert';

import 'package:heliolytics/data/models/ai_chat.dart';

const AiSource aiSource = AiSource(
  kind: 'trend',
  label: 'Recovery, 14 to 26 Dec',
  metric: 'readiness',
  from: '2026-12-14',
  to: '2026-12-26',
);

final DateTime aiAskedAt = DateTime.utc(2026, 12, 26, 3);

AiMessage aiQuestion(String text, {String id = 'q1'}) => AiMessage(
  id: id,
  role: AiRole.user,
  text: text,
  status: AiMessageStatus.done,
  sources: const [],
  createdAt: aiAskedAt,
);

AiMessage aiAnswer({
  String id = 'a1',
  String text = 'Your recovery is 64 today.',
  bool running = false,
  bool stopped = false,
  String? error,
  List<AiSource> sources = const [],
}) => AiMessage(
  id: id,
  role: AiRole.assistant,
  text: text,
  status: running
      ? AiMessageStatus.running
      : stopped
      ? AiMessageStatus.stopped
      : error == null
      ? AiMessageStatus.done
      : AiMessageStatus.failed,
  sources: sources,
  createdAt: aiAskedAt,
  error: error,
);

/// One server-sent event with JSON [data].
String sse(String event, Map<String, dynamic> data) =>
    'event: $event\ndata: ${jsonEncode(data)}\n\n';
