import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/services/ai/answer_events.dart';
import 'package:heliolytics/data/services/ai/answer_feed.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import '../../../support/ai_chats.dart';

/// A server whose next connections are scripted: a text is sent and then cut,
/// anything else is thrown.
class _Server {
  _Server(this.replies);

  final List<Object> replies;
  final List<CancelToken> connections = [];

  Future<Stream<Uint8List>> open(CancelToken cancel) async {
    connections.add(cancel);
    final reply = replies.length > 1 ? replies.removeAt(0) : replies.first;
    if (reply is! String) throw reply;
    return Stream.value(utf8.encode(reply));
  }
}

final _running = aiAnswer(text: 'Your', running: true);
final _snapshot = sse('snapshot', _running.toJson());
final _done = sse('done', aiAnswer().toJson());
final _noNetwork = DioException.connectionError(
  requestOptions: RequestOptions(),
  reason: 'no network',
);

void main() {
  test('a cut answer is followed on a new connection until it is done', () {
    fakeAsync((async) {
      final server = _Server([_snapshot, _noNetwork, '$_snapshot$_done']);
      final events = <AnswerEvent>[];
      var ended = false;
      AnswerFeed(server.open).events.listen(
        events.add,
        onDone: () => ended = true,
      );

      async.flushMicrotasks();
      expect(server.connections, hasLength(1));
      async.elapse(const Duration(seconds: 1));
      expect(server.connections, hasLength(2));
      async.elapse(const Duration(milliseconds: 1999));
      expect(server.connections, hasLength(2));
      async.elapse(const Duration(milliseconds: 1));

      expect(server.connections, hasLength(3));
      expect(events.last, isA<AnswerDone>());
      expect(ended, isTrue);
      async.elapse(const Duration(minutes: 1));
      expect(server.connections, hasLength(3));
    });
  });

  test('it gives up after the 8 second wait and tells why', () {
    fakeAsync((async) {
      final server = _Server([_noNetwork]);
      final errors = <Object>[];
      AnswerFeed(server.open).events.listen((_) {}, onError: errors.add);

      async.elapse(const Duration(seconds: 14));
      expect(server.connections, hasLength(4));
      expect(errors, isEmpty);
      async.elapse(const Duration(seconds: 1));
      expect(server.connections, hasLength(5));
      expect(errors, [_noNetwork]);
    });
  });

  test('a refusal ends it at once; a busy server does not', () {
    fakeAsync((async) {
      const refused = ApiException(type: ApiFailureType.notFound, path: '/');
      const busy = ApiException(type: ApiFailureType.serverBusy, path: '/');
      final server = _Server([busy, refused]);
      final errors = <Object>[];
      AnswerFeed(server.open).events.listen((_) {}, onError: errors.add);

      async.elapse(const Duration(seconds: 1));
      expect(errors, [refused]);
      expect(server.connections, hasLength(2));
    });
  });

  test('cancelling closes the connection and stops the waits', () {
    fakeAsync((async) {
      final server = _Server([_snapshot]);
      final events = AnswerFeed(server.open).events.listen((_) {});
      async.flushMicrotasks();

      unawaited(events.cancel());
      async.elapse(const Duration(minutes: 1));

      expect(server.connections.single.isCancelled, isTrue);
      expect(async.pendingTimers, isEmpty);
    });
  });
}
