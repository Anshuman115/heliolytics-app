/// Shares identical GETs that are already in flight.
///
/// One Today load reads the same day's daily metrics and sleep twice: once for
/// the day bundle and once for the stress strip. This registry joins those
/// reads into one request and drops the entry the moment it settles. It keeps
/// no reply, so a later read always asks the server again.
///
/// A read is only shared with the same origin and phone key, the same route
/// and the same parameters. [invalidate] moves the registry to a new epoch:
/// an accepted ingest, an edit or a confirmed deletion must not be answered by
/// a read that started before it.
library;

import 'package:flutter/foundation.dart';

class _PendingRead {
  const _PendingRead(this.epoch, this.future);

  final int epoch;
  final Future<Map<String, dynamic>> future;
}

class ReadRequests {
  ReadRequests._();

  /// The one registry every API service reads through. Services are built per
  /// route but the request is the same, so sharing cannot live on one service.
  static final ReadRequests instance = ReadRequests._();

  final Map<String, _PendingRead> _inFlight = {};
  int _epoch = 0;

  Future<Map<String, dynamic>> share({
    required String account,
    required String path,
    required Map<String, String>? query,
    required Future<Map<String, dynamic>> Function() read,
  }) {
    final key = _key(account, path, query);
    final pending = _inFlight[key];
    if (pending != null && pending.epoch == _epoch) return pending.future;
    late final Future<Map<String, dynamic>> future;
    future = Future<Map<String, dynamic>>.sync(read).whenComplete(() {
      final current = _inFlight[key];
      if (identical(current?.future, future)) _inFlight.remove(key);
    });
    _inFlight[key] = _PendingRead(_epoch, future);
    return future;
  }

  /// Ends the current epoch. A read that started before this call is never
  /// joined to one that starts after it. Called after an accepted ingest and
  /// after a confirmed edit or deletion.
  void invalidate() {
    _inFlight.clear();
    _epoch++;
  }

  /// Returns the registry to an empty state between tests.
  @visibleForTesting
  void reset() => invalidate();

  /// The account is the origin plus the phone key fingerprint, so another
  /// account or another server never shares a reply with this one.
  static String _key(String account, String path, Map<String, String>? query) {
    final buffer = StringBuffer(account)
      ..write('\n')
      ..write(path);
    if (query != null && query.isNotEmpty) {
      final keys = query.keys.toList()..sort();
      for (final key in keys) {
        buffer
          ..write('&')
          ..write(Uri.encodeQueryComponent(key))
          ..write('=')
          ..write(Uri.encodeQueryComponent(query[key]!));
      }
    }
    return buffer.toString();
  }
}
