import 'dart:async';
import 'dart:convert';

import 'package:heliolytics/data/models/ai_chat.dart';

/// One step of an answer the server is writing.
sealed class AnswerEvent {
  const AnswerEvent();
}

/// The whole answer so far. It replaces the text shown before it.
class AnswerSnapshot extends AnswerEvent {
  const AnswerSnapshot(this.message);

  final AiMessage message;
}

/// The next piece of text.
class AnswerDelta extends AnswerEvent {
  const AnswerDelta(this.text);

  final String text;
}

/// The data the AI is reading now.
class AnswerUsing extends AnswerEvent {
  const AnswerUsing(this.source);

  final AiSource source;
}

/// The finished answer, and the last event.
class AnswerDone extends AnswerEvent {
  const AnswerDone(this.message);

  final AiMessage message;
}

/// Reads server-sent events from [bytes]. A chunk may end anywhere, also in
/// the middle of a character. Comments and events this app does not know are
/// skipped, and so is an event the connection cut before its blank line.
Stream<AnswerEvent> decodeAnswerEvents(Stream<List<int>> bytes) async* {
  var name = '';
  var data = '';
  final lines = utf8.decoder.bind(bytes).transform(const LineSplitter());
  await for (final line in lines) {
    if (line.isEmpty) {
      final event = data.isEmpty ? null : _event(name, data);
      name = '';
      data = '';
      if (event != null) yield event;
    } else if (line.startsWith('event:')) {
      name = line.substring(6).trim();
    } else if (line.startsWith('data:')) {
      data += line.substring(5).trimLeft();
    }
  }
}

AnswerEvent? _event(String name, String data) {
  Map<String, dynamic> body() => jsonDecode(data) as Map<String, dynamic>;
  return switch (name) {
    'snapshot' => AnswerSnapshot(AiMessage.fromJson(body())),
    'delta' => AnswerDelta(body()['text'] as String),
    'using' => AnswerUsing(AiSource.fromJson(body())),
    'done' => AnswerDone(AiMessage.fromJson(body())),
    _ => null,
  };
}
