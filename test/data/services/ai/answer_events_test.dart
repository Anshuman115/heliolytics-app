import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/services/ai/answer_events.dart';
import '../../../support/ai_chats.dart';

Future<List<String>> _decode(List<List<int>> chunks) async => [
  await for (final event in decodeAnswerEvents(Stream.fromIterable(chunks)))
    switch (event) {
      AnswerSnapshot(:final message) => 'snapshot ${message.text}',
      AnswerDelta(:final text) => 'delta $text',
      AnswerUsing(:final source) => 'using ${source.label}',
      AnswerDone(:final message) => 'done ${message.status.name}',
    },
];

void main() {
  final stream = utf8.encode(
    '${sse('snapshot', aiAnswer(text: '', running: true).toJson())}'
    ': still here\n\n'
    '${sse('using', aiSource.toJson())}'
    '${sse('delta', {'text': 'HRV 57 ms, −2 °C 🌙'})}'
    '${sse('later', {'text': 'an event from a newer server'})}'
    '${sse('done', aiAnswer(text: 'HRV').toJson())}',
  );
  const expected = [
    'snapshot ',
    'using Recovery, 14 to 26 Dec',
    'delta HRV 57 ms, −2 °C 🌙',
    'done done',
  ];

  test('a chunk may end at any byte, also inside a character', () async {
    for (var cut = 0; cut <= stream.length; cut++) {
      expect(
        await _decode([stream.sublist(0, cut), stream.sublist(cut)]),
        expected,
        reason: 'cut at byte $cut',
      );
    }
    expect(
      await _decode([
        for (final byte in stream) [byte],
      ]),
      expected,
    );
  });

  test('an event cut before its blank line is dropped', () async {
    final whole = sse('delta', {'text': 'one'});
    final cut = sse('delta', {'text': 'two'}).trimRight();
    expect(await _decode([utf8.encode('$whole$cut')]), ['delta one']);
  });
}
