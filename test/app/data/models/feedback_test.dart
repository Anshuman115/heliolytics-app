import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/feedback.dart';

void main() {
  group('FeedbackNote', () {
    test('serialises the kind, text, version and attached log', () {
      const note = FeedbackNote(
        kind: FeedbackKind.bug,
        text: 'Sleep strip is hard to read at night.',
        appVersion: '1.9.0',
        log: 'line one\nline two',
      );

      expect(note.toJson(), {
        'kind': 'bug',
        'text': 'Sleep strip is hard to read at night.',
        'appVersion': '1.9.0',
        'log': 'line one\nline two',
      });
      expect(FeedbackNote.fromJson(note.toJson()).toJson(), note.toJson());
    });

    test('a note without a log omits the log key', () {
      const note = FeedbackNote(
        kind: FeedbackKind.idea,
        text: 'Bigger dots at night.',
        appVersion: '1.9.0',
      );

      expect(note.toJson().containsKey('log'), isFalse);
      expect(FeedbackNote.fromJson(note.toJson()).kind, FeedbackKind.idea);
    });
  });

  group('FeedbackReply', () {
    test('parses what the server answered to a sent note', () {
      final json =
          jsonDecode(
                File('assets/fixtures/routes/feedback.json').readAsStringSync(),
              )
              as Map<String, dynamic>;

      final reply = FeedbackReply.fromJson(json);

      expect(reply.id, 'fb_01');
      expect(reply.received, isTrue);
    });

    test('round trips the fixture without losing a key', () {
      final reply = FeedbackReply.fromJson(
        jsonDecode(
              File('assets/fixtures/routes/feedback.json').readAsStringSync(),
            )
            as Map<String, dynamic>,
      );

      expect(FeedbackReply.fromJson(reply.toJson()).toJson(), reply.toJson());
    });
  });
}
