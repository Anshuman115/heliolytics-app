import 'dart:async';
import 'dart:convert';

import 'package:get/get.dart';
import 'package:talker/talker.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';

/// The Logs page states OpenPencil draws.
enum LogsPageState {
  /// Today's list holds no entries.
  empty,

  /// Today's list holds at least one entry.
  populated,
}

/// The filter chips above the log list.
enum LogsFilter {
  all,
  info,
  warning,
  error;

  /// Whether a line at [level] passes this chip. All passes every line; the
  /// other chips keep their own level only.
  bool keeps(LogLevel? level) {
    switch (this) {
      case LogsFilter.all:
        return true;
      case LogsFilter.info:
        return level == LogLevel.info;
      case LogsFilter.warning:
        return level == LogLevel.warning;
      case LogsFilter.error:
        return level == LogLevel.error || level == LogLevel.critical;
    }
  }
}

/// One entry in the log list.
class LogEntry {
  const LogEntry({
    required this.at,
    required this.message,
    required this.level,
  });

  final DateTime at;
  final String message;
  final LogLevel? level;

  /// The level's short name for the row, `INFO`, `WARN`, `ERROR` and so on.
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

  /// The message without the leading bracketed tokens: AppLogger's `[tag]`
  /// and, for lines read back from disk, Talker's `[time]`.
  String get text {
    var rest = message;
    while (rest.startsWith('[')) {
      final end = rest.indexOf('] ');
      if (end < 0) break;
      rest = rest.substring(end + 2);
    }
    return rest;
  }
}

/// Strap › Logs (Y11): today's app log, newest first, with level chips.
///
/// Reads the live Talker history when it has entries, and otherwise the lines
/// persisted to disk (which also covers a restart). Holds numbers and rules
/// only; the view formats them.
class LogsController extends GetxController {
  LogsController({required AppLogger logger, DateTime Function()? now})
    : _logger = logger,
      _now = now ?? DateTime.now;

  final AppLogger _logger;
  final DateTime Function() _now;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rx<LogsFilter> filter = LogsFilter.all.obs;
  final RxList<LogEntry> entries = <LogEntry>[].obs;

  /// True while the trash action runs.
  final RxBool clearing = false.obs;

  /// Why the last clear failed, if it did.
  final RxnString clearError = RxnString();

  int _generation = 0;
  Future<void>? _clearInFlight;
  List<LogEntry> _all = const [];

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the log entries. An older read never replaces a newer one.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    List<LogEntry> read;
    try {
      read = await _read();
    } catch (_) {
      read = const [];
    }
    if (generation != _generation) return;
    _all = read;
    _apply();
    status.value = LoadStatus.ready;
  }

  Future<List<LogEntry>> _read() async {
    final talker = _logger.talker;
    final history = talker.history;
    if (history.isNotEmpty) {
      return [
        for (final data in history)
          LogEntry(
            at: data.time,
            message: data.message ?? '',
            level: data.logLevel,
          ),
      ];
    }
    final lines = await _logger.readAllLines();
    final parsed = <LogEntry>[];
    for (final line in lines) {
      final entry = _parse(line);
      if (entry != null) parsed.add(entry);
    }
    return parsed;
  }

  LogEntry? _parse(String line) {
    try {
      final json = jsonDecode(line) as Map<String, dynamic>;
      final at = DateTime.tryParse(json['ts'] as String? ?? '');
      if (at == null) return null;
      return LogEntry(
        at: at,
        message: json['message'] as String? ?? '',
        level: _levelByName(json['level'] as String?),
      );
    } catch (_) {
      return null;
    }
  }

  LogLevel? _levelByName(String? name) {
    if (name == null) return null;
    for (final level in LogLevel.values) {
      if (level.name == name) return level;
    }
    return null;
  }

  void _apply() {
    final today = istToday(now: _now());
    entries.assignAll([
      for (final entry in _all.reversed)
        if (istToday(now: entry.at) == today && filter.value.keeps(entry.level))
          entry,
    ]);
  }

  /// Entries today that [chip] keeps, for the chip's count.
  int countFor(LogsFilter chip) {
    final today = istToday(now: _now());
    return _all
        .where((e) => istToday(now: e.at) == today && chip.keeps(e.level))
        .length;
  }

  /// Switches the chip and refilters the list.
  void setFilter(LogsFilter chip) {
    filter.value = chip;
    _apply();
  }

  /// The page state OpenPencil names, from the filtered list.
  LogsPageState get state =>
      entries.isEmpty ? LogsPageState.empty : LogsPageState.populated;

  /// Deletes the stored history.
  ///
  /// A second call while one runs returns the running one. On success the
  /// list is empty. On failure the entries are kept and [clearError] holds
  /// why; retrying clears again.
  Future<void> clear() {
    final open = _clearInFlight;
    if (open != null) return open;
    final call = _clear().whenComplete(() => _clearInFlight = null);
    _clearInFlight = call;
    return call;
  }

  Future<void> _clear() async {
    clearing.value = true;
    clearError.value = null;
    try {
      _logger.talker.cleanHistory();
      _all = const [];
      _apply();
    } catch (error) {
      clearError.value = '$error';
    } finally {
      clearing.value = false;
    }
  }
}
