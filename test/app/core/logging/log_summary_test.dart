import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:talker/talker.dart';
import 'package:talker_dio_logger/talker_dio_logger.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';

import 'package:heliolytics/app/core/logging/log_record.dart';
import 'package:heliolytics/app/core/logging/log_summary.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/data/services/sync/sync_trace.dart';
import 'package:heliolytics/app/data/services/sync/sync_trace_vocabulary.dart';

void main() {
  group('HTTP lines the app logger really persists', () {
    test('a Today read exports route, sorted query, status and time', () async {
      final lines = await _httpLines(
        '/api/daily-metrics?to=2026-12-19&from=2026-12-18',
      );

      expect(lines, hasLength(2));
      expect(
        safeLogSummary(record(lines[0])),
        'HTTP GET request /api/daily-metrics?from=2026-12-18&to=2026-12-19',
      );
      expect(
        safeLogSummary(record(lines[1])),
        matches(
          RegExp(
            r'^HTTP GET response /api/daily-metrics\?from=2026-12-18'
            r'&to=2026-12-19 status=200 ms=\d+$',
          ),
        ),
      );
      for (final line in lines) {
        expect(safeLogSummary(record(line)), isNot(contains('example.test')));
        expect(safeLogSummary(record(line)), isNot(contains('https')));
      }
    });

    test('a private query is withheld whole, the route stays', () async {
      for (final query in [
        '?token=abc',
        '?from=2026-12-18&apiKey=x',
        '?lat=1.5',
        '?from=a%20b',
        '?Bad=1',
        '?from=1&from=2',
      ]) {
        final lines = await _httpLines('/api/daily-metrics$query');
        expect(
          safeLogSummary(record(lines[0])),
          'HTTP GET request /api/daily-metrics query=withheld',
          reason: query,
        );
      }
    });

    test('an odd path or foreign prefix exports a bare method', () async {
      for (final path in [
        '/api/user@example.com/x',
        '/api/a%20b',
        '/api//x',
        '/other/x',
        '/api/${'a' * 65}',
      ]) {
        final lines = await _httpLines(path);
        expect(safeLogSummary(record(lines[0])), 'HTTP GET', reason: path);
        expect(safeLogSummary(record(lines[1])), 'HTTP GET', reason: path);
      }
    });

    test('an error line keeps kind and status, never the error text', () async {
      final lines = await _httpLines('/api/metrics/hr?day=2026-12-19', 503);

      expect(
        safeLogSummary(record(lines[1])),
        matches(
          RegExp(
            r'^HTTP GET (response|error) /api/metrics/hr\?day=2026-12-19 '
            r'status=503 ms=\d+$',
          ),
        ),
      );
    });
  });

  test('a real SyncTrace run survives export validation', () {
    final lines = _run((trace) {
      trace.start(phase: 'connecting', lease: 'none');
      trace.enterPhase('fetching', lease: 'none');
      trace.lease('sync');
      trace.kindDone(
        kind: '0x01',
        from: _from,
        to: _to,
        bytes: 4096,
        elapsed: const Duration(milliseconds: 1200),
        outcome: 'complete',
      );
      trace.kindDone(
        kind: '0x06',
        from: _from,
        to: _to,
        bytes: 900,
        elapsed: const Duration(milliseconds: 1200),
        outcome: 'complete',
        shared: true,
        unmatched: 2,
      );
      trace.kindSkipped(kind: 'ch0001_08', reason: 'module_version');
      trace.lease('none');
      trace.enterPhase('uploading', lease: 'none');
      trace.receipt(
        part: 1,
        bytes: 3380000,
        elapsed: const Duration(milliseconds: 1270),
        receipt: 'accepted',
        storedRows: 42,
      );
      trace.receipt(
        part: 2,
        bytes: 100,
        elapsed: const Duration(milliseconds: 90),
        receipt: 'request_rejected',
        reason: 'request_rejected',
        status: 422,
      );
      trace.end(
        'accepted',
        partial: false,
        storedRows: 42,
        missing: const ['0x26', 'ch0001_08'],
        link: 'connected',
        lease: 'none',
      );
    });

    expect(lines.first, startsWith('sync run=1 '));
    _expectExported(lines);
    final unmatched = lines.firstWhere((line) => line.contains('kind=0x06'));
    expect(
      safeLogSummary(record('[sync] $unmatched')),
      contains('unmatched=2'),
    );
    final rejected = lines.firstWhere((line) => line.contains('status=422'));
    expect(safeLogSummary(record('[sync] $rejected')), contains('status=422'));
  });

  test('every reason, receipt, outcome, lease and link round-trips', () {
    final reasons = <String>{
      ...SyncTraceReason.all,
      for (final failure in BandFailure.values) syncTraceReasonForBand(failure),
      syncTraceReasonForBand(null),
      for (final type in ApiFailureType.values) syncTraceReasonForApi(type),
      for (final cause in SyncFailureCause.values)
        syncTraceReasonForCause(cause),
    };
    expect(
      reasons,
      SyncTraceReason.all,
      reason: 'every mapper answers inside the shared reason list',
    );

    final lines = <String>[];
    for (final reason in reasons) {
      lines.addAll(
        _run((trace) {
          trace.start(phase: 'fetching');
          trace.kindSkipped(kind: '0x01', reason: reason);
          trace.receipt(
            part: 1,
            bytes: 1,
            elapsed: Duration.zero,
            receipt: 'refused',
            reason: reason,
            status: 503,
          );
          trace.end('failed', reason: reason);
        }),
      );
    }
    for (final outcome in const [
      'complete',
      'empty',
      'rejected',
      'timed_out',
      'incomplete',
      'failed',
      'skipped',
      'accepted',
      'partial',
      'nothing_new',
    ]) {
      lines.addAll(
        _run((trace) {
          trace.start(phase: 'fetching');
          trace.kindDone(
            kind: 'ch0001_08',
            from: _from,
            to: _to,
            bytes: 0,
            elapsed: Duration.zero,
            outcome: outcome,
          );
          trace.end(outcome);
        }),
      );
    }
    for (final receipt in const [
      'accepted',
      'partial',
      'refused',
      'request_rejected',
      'blocked',
    ]) {
      lines.addAll(
        _run((trace) {
          trace.start(phase: 'uploading');
          trace.receipt(
            part: 1,
            bytes: 1,
            elapsed: Duration.zero,
            receipt: receipt,
          );
          trace.end('accepted');
        }),
      );
    }
    for (final trigger in const [
      'manual',
      'automatic',
      'setup',
      'resend',
      'retry_upload',
    ]) {
      for (final link in BandLinkState.values) {
        for (final op in BandSessionOp.values) {
          lines.addAll(
            _run(
              (trace) {
                trace.start(phase: 'connecting', lease: syncTraceLeaseFor(op));
                trace.lease(syncTraceLeaseFor(op));
                trace.end(
                  'nothing_new',
                  link: link.name,
                  lease: syncTraceLeaseFor(op),
                );
              },
              trigger: trigger,
              link: link.name,
            ),
          );
        }
      }
    }

    _expectExported(lines);
  });

  test('every event the trace writes is in the shared event list', () {
    final lines = _run((trace) {
      trace.start(phase: 'connecting');
      trace.enterPhase('fetching');
      trace.lease('sync');
      trace.kindDone(
        kind: '0x01',
        from: _from,
        to: _to,
        bytes: 1,
        elapsed: Duration.zero,
        outcome: 'complete',
      );
      trace.kindSkipped(kind: '0x01', reason: 'window_skip');
      trace.receipt(
        part: 1,
        bytes: 1,
        elapsed: Duration.zero,
        receipt: 'accepted',
      );
      trace.end('accepted');
    });
    final events = {
      for (final line in lines)
        RegExp(r'event=(\S+)').firstMatch(line)!.group(1)!,
    };
    expect(events, SyncTraceEvent.all);
  });

  test('unknown keys, unsafe values and free text fail closed', () {
    for (final line in [
      '[sync] sync run=2 phase=idle event=run_end foo=bar',
      '[sync] sync run=2 phase=idle event=run_end mac=AA:BB:CC:DD:EE:FF',
      '[sync] sync run=2 phase=idle event=run_end reason=hunter2',
      '[sync] sync run=2 phase=idle event=run_end status=12',
      '[sync] sync run=2 phase=idle event=run_end kind=../../etc',
      '[sync] sync run=2 phase=idle event=run_end from=not-a-date',
      '[sync] sync run=0 phase=idle event=run_end',
      '[sync] sync run=2 phase=idle event=run_end bytes=12abc',
      '[sync] sync run=2 phase=idle event=run_end partial=yes',
      '[sync] sync run=2 run=3 phase=idle event=run_end',
      '[sync] sync run=2 phase=idle event=run_end free text',
    ]) {
      expect(
        safeLogSummary(record(line)),
        '[sync] trace withheld',
        reason: line,
      );
    }
  });

  test('free-form content only yields allowlisted words and metadata', () {
    expect(
      safeLogSummary(record('hrv=52 rhr=41 breath=14.2')),
      'event recorded',
    );
    expect(safeLogSummary(record('X-Custom: value')), 'event recorded');
    // A line without Talker's `[http-<kind>]` head is not a persisted Dio
    // line, so it keeps the old bare summary.
    expect(safeLogSummary(record('GET /path?private=abc')), 'HTTP GET');
    expect(
      safeLogSummary(record('restored saved upload xyz')),
      'restored saved',
    );
    expect(
      safeLogSummary(record('Band connected and saved')),
      'connected saved',
    );
    expect(
      safeLogSummary(record('failed "secrets" bytes=12 elapsed_ms=4 user=abc')),
      'failed bytes=12 elapsed_ms=4',
    );
    expect(
      safeLogSummary(record('[AA:BB:CC:DD:EE:FF] body text')),
      'event recorded',
    );
    expect(
      safeLogSummary(record('[secretvalue123] body text')),
      'event recorded',
    );
    expect(
      safeLogSummary(record('[backup] hrv=52')),
      '[backup] event recorded',
    );
    expect(
      safeLogSummary(
        record(
          '[log] | 9:30:00 | [sync] sync run=1 phase=idle '
          'event=run_end outcome=accepted',
        ),
      ),
      '[sync] run=1 phase=idle event=run_end outcome=accepted',
    );
  });
}

LogRecord record(String message) => LogRecord(
  at: DateTime.utc(2026, 12, 19),
  message: message,
  level: LogLevel.info,
);

final _from = DateTime.utc(2026, 1, 1);
final _to = DateTime.utc(2026, 12, 19, 8, 14, 2, 330, 367);

/// The lines a real [SyncTrace] writes for [body], as the app log stores
/// them: the trace line itself starts `sync run=`, and the logger adds the
/// `[sync]` tag in front.
List<String> _run(
  void Function(SyncTrace trace) body, {
  String trigger = 'manual',
  String? link,
}) {
  final lines = <String>[];
  body(SyncTrace(run: 1, trigger: trigger, link: link, log: lines.add));
  return lines;
}

/// Every trace line exports in full: same tokens, none withheld.
void _expectExported(List<String> lines) {
  for (final line in lines) {
    final summary = safeLogSummary(record('[sync] $line'));
    expect(summary, startsWith('[sync] run='), reason: line);
    expect(summary, isNot(contains('withheld')), reason: line);
    final exported = summary.substring('[sync] '.length).split(' ').toSet();
    final written = line.substring('sync '.length).split(' ').toSet();
    expect(exported, written, reason: line);
  }
}

/// The request and response lines a real [TalkerDioLogger] with the app's
/// settings persists for one GET of [pathAndQuery] answered with [status].
Future<List<String>> _httpLines(String pathAndQuery, [int status = 200]) async {
  final lines = <String>[];
  final talker = Talker(
    settings: TalkerSettings(enabled: true, useConsoleLogs: false),
    observer: _CaptureObserver(lines),
  );
  final dio = Dio(BaseOptions(validateStatus: (_) => true))
    ..interceptors.add(
      TalkerDioLogger(talker: talker, settings: AppLogger.httpLogSettings),
    );
  final url = 'https://example.test$pathAndQuery';
  DioAdapter(dio: dio, matcher: const UrlRequestMatcher(matchMethod: true))
      .onGet(url, (server) => server.reply(status, {'private': 'SECRET'}));
  await dio.get(url);
  return lines;
}

class _CaptureObserver extends TalkerObserver {
  _CaptureObserver(this.lines);

  final List<String> lines;

  @override
  void onLog(TalkerData log) =>
      lines.add(persistedHttpMessage(log) ?? log.message ?? '');
}
