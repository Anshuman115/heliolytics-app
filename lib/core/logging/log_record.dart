import 'dart:convert';

import 'package:talker/talker.dart';

/// One retained log entry, parsed from disk or delivered as a live update.
class LogRecord {
  const LogRecord({
    required this.at,
    required this.message,
    required this.level,
    this.sequence,
  });

  final DateTime at;
  final String message;
  final LogLevel? level;

  /// The store's durable event number. Null on lines written by builds before
  /// sequencing existed.
  final int? sequence;

  /// The level's short name for a row, `INFO`, `WARN`, `ERROR` and so on.
  String get levelLabel {
    switch (level) {
      case LogLevel.error:
        return 'ERROR';
      case LogLevel.critical:
        return 'CRIT';
      case LogLevel.warning:
        return 'WARN';
      case LogLevel.info:
        return 'INFO';
      case LogLevel.debug:
        return 'DEBUG';
      case LogLevel.verbose:
        return 'VERB';
      case null:
        return 'INFO';
    }
  }

  /// AppLogger's bracketed tag when it looks like a tag rather than data.
  String? get tag {
    var rest = message;
    final legacy = _legacyTalkerPrefix.firstMatch(rest);
    if (legacy != null) rest = rest.substring(legacy.end);
    if (!rest.startsWith('[')) return null;
    final end = rest.indexOf('] ');
    if (end <= 1) return null;
    final candidate = rest.substring(1, end);
    return _tagPattern.hasMatch(candidate) ? candidate : null;
  }

  /// The message without AppLogger's `[tag]` and, for lines written by older
  /// builds, Talker's `[title] | [time] |` prefix.
  String get text {
    var rest = message;
    final legacy = _legacyTalkerPrefix.firstMatch(rest);
    if (legacy != null) rest = rest.substring(legacy.end);
    while (rest.startsWith('[')) {
      final end = rest.indexOf('] ');
      if (end < 0) break;
      rest = rest.substring(end + 2);
    }
    return rest;
  }

  /// Parses one stored JSON line. Returns null for malformed lines, missing or
  /// invalid timestamps and non-object payloads so callers can skip them.
  static LogRecord? tryParse(String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return null;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map<String, dynamic>) return null;
      final at = DateTime.tryParse(decoded['ts'] as String? ?? '');
      if (at == null) return null;
      final sequence = decoded['seq'];
      return LogRecord(
        at: at,
        message: decoded['message'] as String? ?? '',
        level: logLevelByName(decoded['level'] as String?),
        sequence: sequence is int && sequence >= 0 ? sequence : null,
      );
    } catch (_) {
      return null;
    }
  }

  /// The level whose [LogLevel.name] is [name], or null when unknown.
  static LogLevel? logLevelByName(String? name) {
    if (name == null) return null;
    for (final level in LogLevel.values) {
      if (level.name == name) return level;
    }
    return null;
  }

  static final RegExp _legacyTalkerPrefix = RegExp(r'^\[[^\]]+\] \| [^|]+ \| ');

  static final RegExp _tagPattern = RegExp(r'^[A-Za-z][A-Za-z0-9_-]{0,31}$');
}

/// One bounded newest-first read of the retained store.
class LogPage {
  const LogPage({
    required this.entries,
    required this.hasMore,
    this.newestSequence,
    this.error,
  });

  final List<LogRecord> entries;

  /// True when at least one older valid entry exists beyond this page.
  final bool hasMore;

  /// Highest durable sequence read in this scan, used as the live cursor.
  final int? newestSequence;

  /// Non-null when any retained file could not be read. The caller must treat
  /// the read as failed rather than as an empty history.
  final Object? error;

  bool get failed => error != null;
}

/// A viewer opening: one bounded snapshot plus live updates after that
/// snapshot's cursor. [updates] never repeats a snapshot entry and never drops
/// a later durable event.
class LogFeed {
  const LogFeed({required this.page, required this.updates});

  final LogPage page;
  final Stream<LogRecord> updates;
}
