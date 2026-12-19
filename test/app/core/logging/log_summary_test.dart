import 'package:flutter_test/flutter_test.dart';
import 'package:talker/talker.dart';

import 'package:heliolytics/app/core/logging/log_record.dart';
import 'package:heliolytics/app/core/logging/log_summary.dart';

void main() {
  test('the final SyncTrace shape survives export validation', () {
    const lines = [
      '[sync] run=1 phase=connecting event=run_start trigger=manual '
          'link=connected lease=none',
      '[sync] run=1 phase=connecting event=phase_start lease=none',
      '[sync] run=1 phase=fetching event=phase_start lease=none',
      '[sync] run=1 phase=fetching event=lease lease=sync',
      '[sync] run=1 phase=fetching event=kind_done kind=0x01 '
          'from=2026-01-01T00:00:00.000Z to=2026-12-19T08:14:02.330367Z '
          'bytes=4096 elapsed_ms=1200 outcome=complete',
      '[sync] run=1 phase=fetching event=lease lease=none',
      '[sync] run=1 phase=uploading event=phase_start lease=none',
      '[sync] run=1 phase=uploading event=part_receipt part=1 '
          'bytes=3380000 elapsed_ms=1270 receipt=accepted stored_rows=42',
      '[sync] run=1 phase=uploading event=phase_end elapsed_ms=1300 '
          'lease=none',
      '[sync] run=1 phase=idle event=run_end outcome=accepted partial=false '
          'stored_rows=42 elapsed_ms=163000 lease=none',
      '[sync] run=2 phase=fetching event=kind_done kind=0x05 '
          'from=2026-01-01T00:00:00.000Z to=2026-12-19T08:14:02.330367Z '
          'bytes=4096 elapsed_ms=1200 outcome=complete shared_elapsed=true',
      '[sync] run=3 phase=idle event=run_end reason=settings',
      '[sync] run=3 phase=idle event=run_end reason=local_save',
      '[sync] run=3 phase=idle event=run_end reason=radio_off',
      '[sync] run=3 phase=idle event=run_end reason=permission_missing',
    ];

    for (final line in lines) {
      final summary = safeLogSummary(record(line));
      expect(summary, startsWith('[sync] '), reason: line);
      final tokens = line.substring('[sync] '.length).split(' ');
      for (final token in tokens) {
        expect(summary, contains(token), reason: line);
      }
      for (final token in summary.substring('[sync] '.length).split(' ')) {
        expect(token, contains('='), reason: summary);
      }
    }
  });

  test('unknown keys, unsafe values and free text fail closed', () {
    for (final line in [
      '[sync] run=2 phase=idle event=run_end foo=bar',
      '[sync] run=2 phase=idle event=run_end kind=../../etc',
      '[sync] run=2 phase=idle event=run_end from=not-a-date',
      '[sync] run=0 phase=idle event=run_end',
      '[sync] run=2 phase=idle event=run_end bytes=12abc',
      '[sync] run=2 phase=idle event=run_end partial=yes',
      '[sync] run=2 run=3 phase=idle event=run_end',
      '[sync] run=2 phase=idle event=run_end reason=hunter2',
      '[sync] run=2 phase=idle event=run_end free text',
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
          '[log] | 9:30:00 | [sync] run=1 phase=idle '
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
