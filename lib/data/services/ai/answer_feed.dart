import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'package:heliolytics/data/services/ai/answer_events.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';

/// Follows one answer until it is done, over as many connections as it takes:
/// the server ends every request at 90 seconds, and a phone loses its network.
///
/// The first event of each connection is a snapshot, so a new connection
/// repeats nothing and misses nothing. Cancelling the subscription closes the
/// connection at once.
class AnswerFeed {
  AnswerFeed(this._open);

  /// The wait before each new try. An event starts the count again.
  static const List<Duration> waits = [
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 8),
  ];

  final Future<Stream<Uint8List>> Function(CancelToken cancel) _open;

  late final StreamController<AnswerEvent> _events = StreamController(
    onListen: () => unawaited(_follow()),
    onCancel: _stop,
  );

  CancelToken _connection = CancelToken();
  Timer? _wait;
  bool _stopped = false;

  /// Ends after [AnswerDone]. Fails with the last error when the server cannot
  /// be reached again, or at once when it refuses the request.
  Stream<AnswerEvent> get events => _events.stream;

  void _stop() {
    _stopped = true;
    _wait?.cancel();
    _connection.cancel();
  }

  Future<void> _follow() async {
    var failures = 0;
    while (true) {
      Object cause = const AnswerCut();
      try {
        final bytes = await _open(_connection);
        await for (final event in decodeAnswerEvents(bytes)) {
          if (_stopped) return;
          failures = 0;
          _events.add(event);
          if (event is AnswerDone) return _finish();
        }
      } catch (error) {
        cause = error;
      }
      if (_stopped) return;
      if (failures == waits.length || isRefusal(cause)) {
        _events.addError(cause);
        return _finish();
      }
      final next = Completer<void>();
      _wait = Timer(waits[failures++], next.complete);
      await next.future;
      _connection = CancelToken();
    }
  }

  void _finish() {
    _connection.cancel();
    unawaited(_events.close());
  }

  /// The server answered and will not answer differently next time.
  static bool isRefusal(Object error) =>
      error is ApiException &&
      error.type != ApiFailureType.serverBusy &&
      error.type != ApiFailureType.serverError &&
      error.type != ApiFailureType.rateLimited;
}

/// The connection ended before the answer did.
class AnswerCut implements Exception {
  const AnswerCut();
}
