import 'dart:async';

import 'package:get/get.dart';
import 'package:talker/talker.dart';

import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/logging/log_record.dart';

/// The Logs page states OpenPencil draws.
enum LogsPageState {
  /// The store holds no entries at all.
  empty,

  /// The filtered list holds entries.
  populated,

  /// The store holds entries, but the search or chip hides all of them.
  filtered,

  /// The stored history could not be read.
  failed,
}

/// The filter chips above the log list.
enum LogsFilter {
  all,
  info,
  warning,
  error;

  /// Whether a line at [level] passes this chip. All passes every line;
  /// Info also keeps legacy lines with no stored level.
  bool keeps(LogLevel? level) {
    switch (this) {
      case LogsFilter.all:
        return true;
      case LogsFilter.info:
        return level == null || level == LogLevel.info;
      case LogsFilter.warning:
        return level == LogLevel.warning;
      case LogsFilter.error:
        return level == LogLevel.error || level == LogLevel.critical;
    }
  }
}

/// One rendered line in the Logs card: a day header or an entry.
class LogsRow {
  const LogsRow.day(this.day, {required this.dividerBefore}) : entry = null;

  const LogsRow.entry(this.entry, {required this.dividerBefore}) : day = null;

  /// The IST calendar day this header names, with no time part.
  final DateTime? day;

  /// The entry this row draws, or null for a day header.
  final LogRecord? entry;

  /// True when a hairline separates this row from the one above it.
  final bool dividerBefore;

  bool get isDay => entry == null;
}

/// A stable key for one entry's expandable row tests and widget keys.
String logRecordKey(LogRecord record) =>
    record.sequence?.toString() ??
    '${record.at.microsecondsSinceEpoch}-${identityHashCode(record)}';

/// Strap › Logs (Y11): every retained day, newest first, with search, level
/// chips, expandable rows and export.
///
/// One [AppLogger.openLogFeed] scan is the history; its stream supplies live
/// rows. Holds numbers and rules only; the view formats them.
class LogsController extends GetxController {
  LogsController({required AppLogger logger, DateTime Function()? now})
    : _logger = logger,
      _now = now ?? DateTime.now;

  final AppLogger _logger;
  final DateTime Function() _now;

  final Rx<LogsFilter> filter = LogsFilter.all.obs;
  final RxString query = ''.obs;
  final RxList<LogRecord> entries = <LogRecord>[].obs;
  final RxList<LogsRow> rows = <LogsRow>[].obs;

  /// True until the history has been read, so an unread list is never called
  /// empty.
  final RxBool loading = true.obs;

  /// True while the trash action runs.
  final RxBool clearing = false.obs;

  /// Why the last clear failed, if it did.
  final RxnString clearError = RxnString();

  /// True while an export is running.
  final RxBool exporting = false.obs;

  /// True when the last export failed and its banner is waiting on Retry.
  final RxBool exportFailed = false.obs;

  /// The store read failure, when the page shows the load-failed card.
  final Rxn<Object> loadError = Rxn<Object>();

  /// The row whose full persisted message is open.
  final Rxn<LogRecord> expanded = Rxn<LogRecord>();

  int _generation = 0;
  Timer? _applyTimer;
  Map<LogsFilter, int> _counts = {for (final c in LogsFilter.values) c: 0};
  int _dayCount = 0;
  DateTime? _visibleDay;
  List<LogRecord> _all = <LogRecord>[];
  Set<int> _seenSequences = <int>{};
  StreamSubscription<LogRecord>? _updates;
  Future<void>? _clearInFlight;
  Future<void>? _exportInFlight;

  /// True when the visible entries span more than one IST day.
  bool get multipleDays => _dayCount > 1;

  /// The only visible IST day, when there is exactly one.
  DateTime? get visibleDay => _visibleDay;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  @override
  void onClose() {
    _generation++;
    _applyTimer?.cancel();
    _closeFeed();
    super.onClose();
  }

  /// Reads the durable history and starts the live feed. A newer read always
  /// wins; older feeds are closed before their rows can land.
  Future<void> load() async {
    final inFlight = _clearInFlight;
    if (inFlight != null) await inFlight;
    await _load();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    loading.value = true;
    loadError.value = null;
    _closeFeed();

    LogFeed feed;
    try {
      feed = await _logger.openLogFeed();
    } catch (error) {
      if (generation != _generation) return;
      _all = <LogRecord>[];
      _seenSequences = <int>{};
      loadError.value = error;
      loading.value = false;
      _apply();
      return;
    }

    final pending = <LogRecord>[];
    var ready = false;
    final updates = feed.updates.listen((record) {
      if (!ready) {
        pending.add(record);
        return;
      }
      _insertLive(record, generation);
    });
    if (generation != _generation) {
      await updates.cancel();
      return;
    }

    _all = List<LogRecord>.of(feed.page.entries);
    _seenSequences = {
      for (final record in _all)
        if (record.sequence != null) record.sequence!,
    };
    loadError.value = feed.page.failed ? feed.page.error : null;
    _apply();
    loading.value = false;
    ready = true;
    for (final record in pending) {
      _insertLive(record, generation);
    }
    if (generation != _generation) {
      await updates.cancel();
      return;
    }
    _updates = updates;
  }

  void _closeFeed() {
    final updates = _updates;
    _updates = null;
    if (updates != null) unawaited(updates.cancel());
  }

  void _insertLive(LogRecord record, int generation) {
    if (generation != _generation) return;
    final sequence = record.sequence;
    if (sequence != null && !_seenSequences.add(sequence)) return;
    _all.insert(0, record);
    // One apply per event-loop turn, however many records arrived in it.
    _applyTimer ??= Timer(Duration.zero, _apply);
  }

  void _apply() {
    _applyTimer?.cancel();
    _applyTimer = null;
    final needle = query.value.trim().toLowerCase();
    final visible = <LogRecord>[];
    final days = <DateTime>{};
    final counts = {for (final c in LogsFilter.values) c: 0};
    for (final record in _all) {
      if (needle.isNotEmpty && !record.message.toLowerCase().contains(needle)) {
        continue;
      }
      for (final chip in LogsFilter.values) {
        if (chip.keeps(record.level)) counts[chip] = counts[chip]! + 1;
      }
      if (!filter.value.keeps(record.level)) continue;
      visible.add(record);
      days.add(istToday(now: record.at));
    }

    _counts = counts;
    entries.assignAll(visible);
    _dayCount = days.length;
    _visibleDay = days.length == 1 ? days.first : null;

    final built = <LogsRow>[];
    if (days.length > 1) {
      DateTime? lastDay;
      var firstInSection = true;
      for (final record in visible) {
        final day = istToday(now: record.at);
        if (lastDay == null || day != lastDay) {
          built.add(LogsRow.day(day, dividerBefore: lastDay != null));
          lastDay = day;
          firstInSection = true;
        }
        built.add(LogsRow.entry(record, dividerBefore: !firstInSection));
        firstInSection = false;
      }
    } else {
      for (var i = 0; i < visible.length; i++) {
        built.add(LogsRow.entry(visible[i], dividerBefore: i > 0));
      }
    }
    rows.assignAll(built);
  }

  /// Entries under [chip] that also pass the current search, for its count.
  int countFor(LogsFilter chip) => _counts[chip]!;

  /// Switches the chip and refilters the list.
  void setFilter(LogsFilter chip) {
    if (filter.value == chip) return;
    filter.value = chip;
    _apply();
  }

  /// Applies a search over every retained day, including live entries.
  void setQuery(String value) {
    if (query.value == value) return;
    query.value = value;
    _apply();
  }

  /// Drops the search and returns to All.
  void clearFilters() {
    query.value = '';
    filter.value = LogsFilter.all;
    _apply();
  }

  /// Opens or closes [record]'s full persisted message.
  void toggleExpanded(LogRecord record) {
    expanded.value = identical(expanded.value, record) ? null : record;
  }

  bool isToday(DateTime day) => day == istToday(now: _now());

  /// The page state OpenPencil names.
  LogsPageState get state {
    if (loadError.value != null) return LogsPageState.failed;
    if (_all.isEmpty) return LogsPageState.empty;
    if (entries.isEmpty) return LogsPageState.filtered;
    return LogsPageState.populated;
  }

  /// Deletes the durable history and the live session history.
  ///
  /// A second call while one runs returns the running one. On success the
  /// list is empty and the filters reset; on failure the entries are kept and
  /// [clearError] holds why. A fresh feed is opened either way.
  Future<void> clear() {
    final open = _clearInFlight;
    if (open != null) return open;
    final call = _clear().whenComplete(() => _clearInFlight = null);
    _clearInFlight = call;
    return call;
  }

  Future<void> _clear() async {
    final inFlight = _exportInFlight;
    if (inFlight != null) await inFlight;

    clearing.value = true;
    clearError.value = null;
    final generation = ++_generation;
    _closeFeed();

    var cleared = false;
    try {
      await _logger.clearLogs();
      cleared = true;
    } catch (error) {
      clearError.value = '$error';
    } finally {
      clearing.value = false;
    }

    if (cleared) {
      _all = <LogRecord>[];
      _seenSequences = <int>{};
      loadError.value = null;
      exportFailed.value = false;
      query.value = '';
      filter.value = LogsFilter.all;
      expanded.value = null;
      _apply();
    }
    if (generation != _generation) return;
    await _load();
  }

  /// Exports every retained entry, independent of the current search or chip.
  ///
  /// A second tap while one runs shares the first call. A failed export keeps
  /// the entries and shows the Retry banner; a cancelled one leaves no banner.
  Future<void> export() {
    final open = _exportInFlight;
    if (open != null) return open;
    final call = _export().whenComplete(() => _exportInFlight = null);
    _exportInFlight = call;
    return call;
  }

  Future<void> _export() async {
    final inFlight = _clearInFlight;
    if (inFlight != null) await inFlight;

    exporting.value = true;
    try {
      final result = await _logger.exportLogs();
      exportFailed.value = result.failed;
    } catch (_) {
      exportFailed.value = true;
    } finally {
      exporting.value = false;
    }
  }
}
