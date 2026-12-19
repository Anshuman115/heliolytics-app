import 'package:heliolytics/app/data/services/sync/sync_log.dart';
import 'package:heliolytics/app/data/services/sync/sync_trace_vocabulary.dart';

/// Writes one trace line; [syncLog] by default, so tests can capture it.
typedef SyncLogWriter = void Function(String message);

/// Opens a trace for a trigger. The orchestrator takes one so tests can
/// capture the real lines without reading the app log.
typedef SyncTraceFactory =
    SyncTrace Function({required String trigger, String? link});

/// Fixed, non-identifying trace for one sync run.
///
/// Every line starts `sync run=<n> phase=<phase> event=<event>` and adds only
/// bounded, space-free key/value fields. It never carries a session id, strap
/// address, account, URL, error text or health value. [run] counts runs in
/// this process; it is not derived from a timestamp or device.
class SyncTrace {
  SyncTrace({
    required this.trigger,
    this.link,
    int? run,
    SyncLogWriter? log,
    DateTime Function()? now,
  }) : run = run ?? _nextRun(),
       _write = log ?? syncLog,
       _now = now ?? DateTime.now {
    _startedAt = _now();
    _phaseStartedAt = _startedAt;
  }

  static int _runs = 0;

  static int _nextRun() => ++_runs;

  final int run;

  /// Why the run started: manual, automatic, setup, resend or retry_upload.
  final String trigger;

  /// The link state already held by the session when the run opened.
  final String? link;

  final SyncLogWriter _write;
  final DateTime Function() _now;
  late final DateTime _startedAt;
  late DateTime _phaseStartedAt;
  String? _phase;

  /// Opens the run in [phase]. Call once, before any phase change.
  void start({required String phase, String? lease}) {
    _phase = phase;
    _phaseStartedAt = _now();
    _write(
      _line(SyncTraceEvent.runStart, {
        'trigger': trigger,
        'link': link,
        'lease': lease,
      }),
    );
  }

  /// Records the lease once a strap operation actually holds it or gives it
  /// back; a phase line alone cannot observe the change inside `withLink`.
  void lease(String lease) {
    _write(_line(SyncTraceEvent.lease, {'lease': lease}));
  }

  /// Moves to [phase]; a repeated phase is not written twice.
  void enterPhase(String phase, {String? lease}) {
    if (_phase == phase) return;
    final at = _now();
    final previous = _phase;
    if (previous != null) {
      _write(
        _line(SyncTraceEvent.phaseEnd, {
          'elapsed_ms': at.difference(_phaseStartedAt).inMilliseconds.toString(),
          'lease': lease,
        }, phase: previous),
      );
    }
    _phase = phase;
    _phaseStartedAt = at;
    _write(_line(SyncTraceEvent.phaseStart, {'lease': lease}));
  }

  /// One fetched, skipped or failed kind, with its START/range and bytes.
  /// [unmatched] counts the workout detail pages kept raw because no single
  /// summary matched them.
  void kindDone({
    required String kind,
    required DateTime from,
    required DateTime to,
    required int bytes,
    required Duration elapsed,
    required String outcome,
    bool shared = false,
    int? unmatched,
  }) {
    _write(
      _line(SyncTraceEvent.kindDone, {
        'kind': kind,
        'from': _iso(from),
        'to': _iso(to),
        'bytes': bytes.toString(),
        'elapsed_ms': elapsed.inMilliseconds.toString(),
        'outcome': outcome,
        'shared_elapsed': shared ? 'true' : null,
        'unmatched': unmatched?.toString(),
      }),
    );
  }

  /// A kind the run did not read. [reason] is a fixed token, never free text.
  void kindSkipped({
    required String kind,
    required String reason,
    DateTime? from,
    DateTime? to,
  }) {
    _write(
      _line(SyncTraceEvent.kindSkipped, {
        'kind': kind,
        'from': from == null ? null : _iso(from),
        'to': to == null ? null : _iso(to),
        'bytes': '0',
        'outcome': 'skipped',
        'reason': reason,
      }),
    );
  }

  /// One upload part's answer: the receipt when stored, otherwise the
  /// bounded failure category.
  void receipt({
    required int part,
    required int bytes,
    required Duration elapsed,
    required String receipt,
    int? storedRows,
    String? reason,
    int? status,
  }) {
    _write(
      _line(SyncTraceEvent.partReceipt, {
        'part': part.toString(),
        'bytes': bytes.toString(),
        'elapsed_ms': elapsed.inMilliseconds.toString(),
        'receipt': receipt,
        'stored_rows': storedRows?.toString(),
        'reason': reason,
        'status': status?.toString(),
      }),
    );
  }

  /// Closes the last phase and the run.
  void end(
    String outcome, {
    String? reason,
    bool? partial,
    int? storedRows,
    Iterable<String> missing = const [],
    String? link,
    String? lease,
  }) {
    final at = _now();
    final previous = _phase;
    if (previous != null) {
      _write(
        _line(SyncTraceEvent.phaseEnd, {
          'elapsed_ms': at.difference(_phaseStartedAt).inMilliseconds.toString(),
          'lease': lease,
        }, phase: previous),
      );
    }
    final missingKeys = missing.toList()..sort();
    _phase = 'idle';
    _write(
      _line(SyncTraceEvent.runEnd, {
        'outcome': outcome,
        'reason': reason,
        'partial': partial?.toString(),
        'stored_rows': storedRows?.toString(),
        'missing': missingKeys.isEmpty ? null : missingKeys.join(','),
        'elapsed_ms': at.difference(_startedAt).inMilliseconds.toString(),
        'link': link,
        'lease': lease,
      }),
    );
  }

  String _line(
    String event,
    Map<String, String?> fields, {
    String? phase,
  }) {
    final buffer = StringBuffer('$syncTraceWord $syncTraceRunKey=$run');
    final active = phase ?? _phase;
    if (active != null) {
      assert(
        isValidSyncTraceValue('phase', active),
        'trace phase outside the shared vocabulary: $active',
      );
      buffer.write(' phase=$active');
    }
    buffer.write(' event=$event');
    for (final field in fields.entries) {
      final value = field.value;
      if (value == null) continue;
      assert(
        isValidSyncTraceValue(field.key, value),
        'trace value outside the shared vocabulary: ${field.key}=$value',
      );
      buffer.write(' ${field.key}=$value');
    }
    return buffer.toString();
  }

  static String _iso(DateTime at) => at.toUtc().toIso8601String();
}
