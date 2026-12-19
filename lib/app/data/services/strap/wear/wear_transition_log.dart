import 'package:heliolytics/app/data/services/storage/settings_store.dart';

/// One stored wear change: worn true, false (off body) or null (unknown).
class WearTransition {
  const WearTransition(this.seconds, this.worn);

  /// Epoch seconds, UTC.
  final int seconds;
  final bool? worn;
}

/// A stretch of time with one wear state.
class WearInterval {
  const WearInterval(this.start, this.end, this.worn);

  final DateTime start;
  final DateTime end;
  final bool? worn;

  Duration get duration => end.difference(start);
}

/// Wear changes per strap, as `(timestamp, worn)` (Reference §7.2). Only
/// changes are stored; the last change in one second wins; writes run one
/// after another. Unknown is never off body.
class WearTransitionLog {
  WearTransitionLog(this._store);

  final SettingsStore _store;

  static const int maxEntries = 10000;

  Future<void> _tail = Future<void>.value();

  static String key(String scope) => 'heliolytics.wear_transitions.$scope';

  List<WearTransition> read(String scope) {
    final raw = _store.getString(key(scope));
    if (raw == null || raw.isEmpty) return const [];
    return [
      for (final part in raw.split(';'))
        if (part.split(':') case [final s, final v])
          if (int.tryParse(s) case final seconds?)
            WearTransition(seconds, v == 'n' ? null : v == '1'),
    ];
  }

  /// Stores a change at [at]. An identical state is not stored again.
  Future<void> record(String scope, DateTime at, bool? worn) =>
      _enqueue(() async {
        final list = read(scope).toList();
        var seconds = at.toUtc().millisecondsSinceEpoch ~/ 1000;
        if (list.isNotEmpty) {
          if (seconds < list.last.seconds) seconds = list.last.seconds;
          if (seconds == list.last.seconds) list.removeLast();
        }
        final before = list.isEmpty ? null : list.last;
        if (before != null && before.worn == worn) {
          // The replaced second changed nothing against its predecessor.
        } else if (before == null && worn == null) {
          // Unknown at the very start says nothing.
        } else {
          list.add(WearTransition(seconds, worn));
        }
        if (list.length > maxEntries) {
          list.removeRange(0, list.length - maxEntries);
        }
        await _write(scope, list);
      });

  /// Closes a state left known by a process that died: unknown from [now].
  Future<void> recover(String scope, DateTime now) {
    final last = read(scope).lastOrNull;
    if (last == null || last.worn == null) return _tail;
    return record(scope, now, null);
  }

  /// Forget: removes one strap's changes.
  Future<void> clear(String scope) => _enqueue(() => _store.remove(key(scope)));

  /// The states from [from] to [to], oldest first. The state at [from] is the
  /// last change at or before it; none before it means unknown.
  List<WearInterval> intervals(String scope, DateTime from, DateTime to) {
    final start = from.toUtc();
    final end = to.toUtc();
    final startSeconds = start.millisecondsSinceEpoch ~/ 1000;
    final endSeconds = end.millisecondsSinceEpoch ~/ 1000;
    bool? state;
    var cursor = start;
    final result = <WearInterval>[];
    for (final change in read(scope)) {
      if (change.seconds <= startSeconds) {
        state = change.worn;
        continue;
      }
      if (change.seconds >= endSeconds) break;
      final at = DateTime.fromMillisecondsSinceEpoch(
        change.seconds * 1000,
        isUtc: true,
      );
      result.add(WearInterval(cursor, at, state));
      cursor = at;
      state = change.worn;
    }
    if (end.isAfter(cursor)) result.add(WearInterval(cursor, end, state));
    return result;
  }

  Future<void> _write(String scope, List<WearTransition> list) {
    if (list.isEmpty) return _store.remove(key(scope));
    return _store.set(
      key(scope),
      list
          .map(
            (c) => '${c.seconds}:${c.worn == null ? 'n' : (c.worn! ? 1 : 0)}',
          )
          .join(';'),
    );
  }

  Future<void> _enqueue(Future<void> Function() job) {
    final run = _tail.then((_) => job());
    _tail = run.catchError((Object _) {});
    return run;
  }
}
