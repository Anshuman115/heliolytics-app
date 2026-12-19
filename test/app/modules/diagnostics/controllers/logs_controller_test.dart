import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:talker/talker.dart';

import 'package:heliolytics/app/core/logging/log_exporter.dart';
import 'package:heliolytics/app/core/logging/log_record.dart';
import 'package:heliolytics/app/modules/diagnostics/controllers/logs_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../diagnostics_test_support.dart';

LogRecord rec(
  DateTime at,
  String message, {
  LogLevel level = LogLevel.info,
  int? sequence,
}) => LogRecord(at: at, message: message, level: level, sequence: sequence);

LogFeed feed(List<LogRecord> entries, {Stream<LogRecord>? updates}) => LogFeed(
  page: LogPage(
    entries: entries,
    hasMore: false,
    newestSequence: entries
        .map((record) => record.sequence)
        .whereType<int>()
        .fold<int?>(null, (a, b) => a == null || b > a ? b : a),
  ),
  updates: updates ?? const Stream<LogRecord>.empty(),
);

LogExportResult exportResult(
  LogExportStatus status, {
  int entries = 0,
  Object? error,
}) => LogExportResult(status: status, entries: entries, error: error);

void main() {
  tearDown(resetGetx);

  test('live records in one turn rebuild the rows once', () async {
    final fixture = LogsFixture();
    addTearDown(fixture.dispose);
    final controller = await fixture.loaded();
    var rebuilds = 0;
    final sub = controller.rows.listen((_) => rebuilds++);
    addTearDown(sub.cancel);

    fixture.emit(rec(diagnosticsNow, '[sync] live 0', sequence: 100));
    await fixture.pump();
    final perApply = rebuilds;
    expect(perApply, greaterThan(0));

    rebuilds = 0;
    for (var i = 1; i <= 25; i++) {
      fixture.emit(rec(diagnosticsNow, '[sync] live $i', sequence: i));
    }
    await fixture.pump();

    expect(rebuilds, perApply);
    expect(controller.entries, hasLength(26));
    expect(controller.countFor(LogsFilter.info), 26);
  });

  group('reading entries', () {
    test('no entries is the empty state', () async {
      final fixture = LogsFixture();
      addTearDown(fixture.dispose);
      final controller = await fixture.loaded();

      expect(controller.entries, isEmpty);
      expect(controller.rows, isEmpty);
      expect(controller.state, LogsPageState.empty);
      expect(controller.multipleDays, isFalse);
    });

    test('all days are newest first with IST day headers', () async {
      final fixture = LogsFixture(
        entries: [
          rec(DateTime.utc(2026, 11, 30, 6, 36), '[dump] newest', sequence: 3),
          rec(
            DateTime.utc(2026, 11, 30, 6, 34),
            '[sync] same day',
            sequence: 2,
          ),
          rec(
            DateTime.utc(2026, 11, 29, 6, 10),
            '[ble] older day',
            level: LogLevel.warning,
            sequence: 1,
          ),
        ],
      );
      addTearDown(fixture.dispose);
      final controller = await fixture.loaded();

      expect(controller.state, LogsPageState.populated);
      expect(controller.multipleDays, isTrue);
      expect(controller.entries.map((record) => record.text), [
        'newest',
        'same day',
        'older day',
      ]);
      expect(
        controller.rows.map(
          (row) => row.isDay
              ? 'day ${row.day!.month}/${row.day!.day}'
              : row.entry!.text,
        ),
        ['day 11/30', 'newest', 'same day', 'day 11/29', 'older day'],
      );
    });

    test('a single day has no headers and keeps the today sub', () async {
      final fixture = LogsFixture(
        entries: [rec(diagnosticsNow, '[sync] only', sequence: 1)],
      );
      addTearDown(fixture.dispose);
      final controller = await fixture.loaded();

      expect(controller.multipleDays, isFalse);
      expect(controller.visibleDay, DateTime.utc(2026, 12, 13));
      expect(controller.isToday(controller.visibleDay!), isTrue);
      expect(controller.rows.single.isDay, isFalse);
    });

    test('live updates prepend and pass the current search and chip', () async {
      final fixture = LogsFixture(
        entries: [rec(diagnosticsNow, '[sync] disk match', sequence: 1)],
      );
      addTearDown(fixture.dispose);
      final controller = await fixture.loaded();
      controller.setQuery('match');

      fixture.emit(
        rec(
          diagnosticsNow.add(const Duration(minutes: 1)),
          '[sync] live match',
          sequence: 2,
        ),
      );
      await fixture.pump();

      expect(controller.entries.map((record) => record.text), [
        'live match',
        'disk match',
      ]);

      fixture.emit(
        rec(
          diagnosticsNow.add(const Duration(minutes: 2)),
          '[sync] live miss',
          sequence: 3,
        ),
      );
      await fixture.pump();
      expect(controller.entries, hasLength(2));
      expect(controller.entries.first.text, 'live match');
    });

    test('search works over every retained day', () async {
      final fixture = LogsFixture(
        entries: [
          rec(diagnosticsNow, '[sync] today needle', sequence: 2),
          rec(
            DateTime.utc(2026, 11, 29, 6, 10),
            '[ble] old needle',
            sequence: 1,
          ),
        ],
      );
      addTearDown(fixture.dispose);
      final controller = await fixture.loaded();

      controller.setQuery('NEEDLE');

      expect(controller.entries, hasLength(2));
      controller.setQuery('today needle');
      expect(controller.entries.single.text, 'today needle');
      expect(controller.state, LogsPageState.populated);
    });

    test('filters keep their levels and count them across all days', () async {
      final fixture = LogsFixture(
        entries: [
          rec(diagnosticsNow, '[sync] plain', sequence: 4),
          rec(
            diagnosticsNow,
            '[ble] drop',
            level: LogLevel.warning,
            sequence: 3,
          ),
          rec(diagnosticsNow, '[ble] lost', level: LogLevel.error, sequence: 2),
          rec(
            DateTime.utc(2026, 11, 29),
            '[ble] fatal',
            level: LogLevel.critical,
            sequence: 1,
          ),
        ],
      );
      addTearDown(fixture.dispose);
      final controller = await fixture.loaded();

      expect(controller.countFor(LogsFilter.all), 4);
      expect(controller.countFor(LogsFilter.info), 1);
      expect(controller.countFor(LogsFilter.warning), 1);
      expect(controller.countFor(LogsFilter.error), 2);

      controller.setFilter(LogsFilter.warning);
      expect(controller.entries.single.text, 'drop');
      controller.setFilter(LogsFilter.error);
      expect(controller.entries.map((record) => record.text), [
        'lost',
        'fatal',
      ]);
    });

    test('Info keeps a legacy record with no level', () async {
      final fixture = LogsFixture(
        entries: [
          LogRecord(
            at: diagnosticsNow,
            message: '[sync] legacy',
            level: null,
            sequence: 1,
          ),
        ],
      );
      addTearDown(fixture.dispose);
      final controller = await fixture.loaded();

      controller.setFilter(LogsFilter.info);

      expect(controller.entries, hasLength(1));
    });

    test('a filtered empty list is not the true empty state', () async {
      final fixture = LogsFixture(
        entries: [rec(diagnosticsNow, '[sync] plain', sequence: 1)],
      );
      addTearDown(fixture.dispose);
      final controller = await fixture.loaded();

      controller.setFilter(LogsFilter.error);

      expect(controller.entries, isEmpty);
      expect(controller.state, LogsPageState.filtered);

      controller.clearFilters();
      expect(controller.filter.value, LogsFilter.all);
      expect(controller.state, LogsPageState.populated);
    });

    test('a read failure is a failed state, never an empty success', () async {
      final fixture = LogsFixture(
        pageFailed: true,
        pageError: StateError('unreadable'),
      );
      addTearDown(fixture.dispose);
      final controller = await fixture.loaded();

      expect(controller.state, LogsPageState.failed);
      expect(controller.entries, isEmpty);
      expect(controller.loadError.value, isA<StateError>());

      fixture.feedHandler = () async =>
          feed([rec(diagnosticsNow, '[sync] restored', sequence: 1)]);
      await controller.load();

      expect(controller.state, LogsPageState.populated);
      expect(controller.loadError.value, isNull);
      expect(controller.entries.single.text, 'restored');
    });

    test(
      'an older read never replaces a newer one and closes its feed',
      () async {
        final fixture = LogsFixture();
        addTearDown(fixture.dispose);
        final firstGate = Completer<LogFeed>();
        final firstUpdates = StreamController<LogRecord>.broadcast();
        final secondUpdates = StreamController<LogRecord>.broadcast();
        var calls = 0;
        fixture.feedHandler = () {
          calls++;
          if (calls == 1) return firstGate.future;
          return Future.value(
            feed([
              rec(diagnosticsNow, '[sync] fresh', sequence: 2),
            ], updates: secondUpdates.stream),
          );
        };
        final controller = fixture.build();

        final first = controller.load();
        await fixture.pump();
        await controller.load();
        firstGate.complete(
          feed([
            rec(diagnosticsNow, '[sync] stale', sequence: 1),
          ], updates: firstUpdates.stream),
        );
        await first;
        await fixture.pump();

        expect(controller.entries.single.text, 'fresh');
        expect(firstUpdates.hasListener, isFalse);
        await firstUpdates.close();
        await secondUpdates.close();
      },
    );

    test('a stale feed cannot add rows after a newer load', () async {
      final fixture = LogsFixture();
      addTearDown(fixture.dispose);
      final firstUpdates = StreamController<LogRecord>.broadcast();
      final secondUpdates = StreamController<LogRecord>.broadcast();
      var calls = 0;
      fixture.feedHandler = () async {
        calls++;
        if (calls == 1) {
          return feed([
            rec(diagnosticsNow, '[sync] old', sequence: 1),
          ], updates: firstUpdates.stream);
        }
        return feed([
          rec(diagnosticsNow, '[sync] fresh', sequence: 2),
        ], updates: secondUpdates.stream);
      };
      final controller = fixture.build();

      await controller.load();
      await controller.load();
      firstUpdates.add(rec(diagnosticsNow, '[sync] stale', sequence: 3));
      await fixture.pump();

      expect(controller.entries.single.text, 'fresh');
      await firstUpdates.close();
      await secondUpdates.close();
    });

    test(
      '1005 entries build one row each without day headers on one day',
      () async {
        final entries = [
          for (var i = 1004; i >= 0; i--)
            rec(
              diagnosticsNow,
              'entry $i',
              level: i % 3 == 0 ? LogLevel.error : LogLevel.info,
              sequence: i + 1,
            ),
        ];
        final fixture = LogsFixture(entries: entries);
        addTearDown(fixture.dispose);
        final controller = await fixture.loaded();

        expect(controller.entries, hasLength(1005));
        expect(controller.rows, hasLength(1005));
        expect(controller.entries.first.text, 'entry 1004');
        expect(controller.entries.last.text, 'entry 0');
        expect(controller.state, LogsPageState.populated);
      },
    );
  });

  group('clear', () {
    test('clears the logger and the list, then reopens the feed', () async {
      final fixture = LogsFixture(
        entries: [rec(diagnosticsNow, '[sync] plain', sequence: 1)],
      );
      addTearDown(fixture.dispose);
      final controller = await fixture.loaded();
      fixture.exportHandler = () async =>
          exportResult(LogExportStatus.failed, error: StateError('share'));
      await controller.export();
      expect(controller.exportFailed.value, isTrue);

      await controller.clear();

      expect(controller.exportFailed.value, isFalse);
      expect(fixture.clearCalls, 1);
      expect(fixture.openCalls, 2);
      expect(controller.entries, isEmpty);
      expect(controller.state, LogsPageState.empty);
      expect(controller.clearError.value, isNull);
      expect(controller.clearing.value, isFalse);
    });

    test('a second tap while one runs shares it', () async {
      final fixture = LogsFixture(
        entries: [rec(diagnosticsNow, '[sync] plain', sequence: 1)],
      );
      addTearDown(fixture.dispose);
      final controller = await fixture.loaded();

      final first = controller.clear();
      final second = controller.clear();
      await first;
      await second;

      expect(identical(first, second), isTrue);
      expect(fixture.clearCalls, 1);
    });

    test('a failure keeps the entries and reports why', () async {
      final fixture = LogsFixture(
        entries: [rec(diagnosticsNow, '[sync] plain', sequence: 1)],
      );
      addTearDown(fixture.dispose);
      fixture.clearHandler = () async => throw StateError('disk');
      final controller = await fixture.loaded();

      await controller.clear();

      expect(controller.entries, hasLength(1));
      expect(controller.clearError.value, contains('disk'));
      expect(controller.clearing.value, isFalse);
    });

    test('resets the search and chip after a successful clear', () async {
      final fixture = LogsFixture(
        entries: [rec(diagnosticsNow, '[sync] plain', sequence: 1)],
      );
      addTearDown(fixture.dispose);
      final controller = await fixture.loaded();
      controller.setQuery('plain');
      controller.setFilter(LogsFilter.info);

      await controller.clear();

      expect(controller.query.value, isEmpty);
      expect(controller.filter.value, LogsFilter.all);
    });

    test('a load already running cannot repopulate after a clear', () async {
      final fixture = LogsFixture();
      addTearDown(fixture.dispose);
      final loadGate = Completer<LogFeed>();
      var calls = 0;
      fixture.feedHandler = () {
        calls++;
        if (calls == 1) return loadGate.future;
        return Future.value(feed(const []));
      };
      final controller = fixture.build();

      final load = controller.load();
      await fixture.pump();
      await controller.clear();
      loadGate.complete(
        feed([rec(diagnosticsNow, '[sync] stale', sequence: 1)]),
      );
      await load;
      await fixture.pump();

      expect(controller.entries, isEmpty);
      expect(controller.state, LogsPageState.empty);
    });

    test('keeps a live feed closed while clear runs', () async {
      final fixture = LogsFixture(
        entries: [rec(diagnosticsNow, '[sync] plain', sequence: 1)],
      );
      addTearDown(fixture.dispose);
      final controller = await fixture.loaded();

      final clear = controller.clear();
      fixture.emit(rec(diagnosticsNow, '[sync] during clear', sequence: 2));
      await clear;
      await fixture.pump();

      expect(controller.entries, isEmpty);
    });
  });

  group('export', () {
    test('exports all entries independent of search and chip', () async {
      final fixture = LogsFixture(
        entries: [
          rec(diagnosticsNow, '[sync] plain', sequence: 1),
          rec(
            diagnosticsNow,
            '[ble] error',
            level: LogLevel.error,
            sequence: 2,
          ),
        ],
      );
      addTearDown(fixture.dispose);
      final controller = await fixture.loaded();
      controller.setQuery('no match');
      controller.setFilter(LogsFilter.error);

      await controller.export();

      expect(fixture.exportCalls, 1);
      expect(controller.exportFailed.value, isFalse);
      expect(controller.entries, isEmpty);
      expect(controller.state, LogsPageState.filtered);
    });

    test('a second tap while one runs shares it', () async {
      final fixture = LogsFixture(
        entries: [rec(diagnosticsNow, '[sync] plain', sequence: 1)],
      );
      addTearDown(fixture.dispose);
      final gate = Completer<LogExportResult>();
      fixture.exportHandler = () => gate.future;
      final controller = await fixture.loaded();

      final first = controller.export();
      final second = controller.export();
      expect(identical(first, second), isTrue);
      gate.complete(exportResult(LogExportStatus.shared, entries: 1));
      await first;
      await second;

      expect(fixture.exportCalls, 1);
      expect(controller.exporting.value, isFalse);
    });

    test('a failure shows the banner and retry clears it', () async {
      final fixture = LogsFixture(
        entries: [rec(diagnosticsNow, '[sync] plain', sequence: 1)],
      );
      addTearDown(fixture.dispose);
      fixture.exportHandler = () async =>
          exportResult(LogExportStatus.failed, error: StateError('share'));
      final controller = await fixture.loaded();

      await controller.export();
      expect(controller.exportFailed.value, isTrue);
      expect(controller.entries, hasLength(1));

      fixture.exportHandler = () async =>
          exportResult(LogExportStatus.shared, entries: 1);
      await controller.export();
      expect(controller.exportFailed.value, isFalse);
      expect(controller.entries, hasLength(1));
    });

    test('a cancelled export leaves no banner and no lost entries', () async {
      final fixture = LogsFixture(
        entries: [rec(diagnosticsNow, '[sync] plain', sequence: 1)],
      );
      addTearDown(fixture.dispose);
      fixture.exportHandler = () async =>
          exportResult(LogExportStatus.cancelled);
      final controller = await fixture.loaded();

      await controller.export();

      expect(controller.exportFailed.value, isFalse);
      expect(controller.entries, hasLength(1));
    });

    test('an export exception shows the banner', () async {
      final fixture = LogsFixture(
        entries: [rec(diagnosticsNow, '[sync] plain', sequence: 1)],
      );
      addTearDown(fixture.dispose);
      fixture.exportHandler = () async => throw StateError('share');
      final controller = await fixture.loaded();

      await controller.export();

      expect(controller.exportFailed.value, isTrue);
      expect(controller.exporting.value, isFalse);
    });
  });

  group('real storage to viewer', () {
    test(
      '1005 stored entries page, search, filter, clear and restart',
      () async {
        final fixture = await RealLogsFixture.create();
        addTearDown(fixture.dispose);
        final base = diagnosticsNow;
        for (var i = 0; i < 1005; i++) {
          await fixture.append(
            base.subtract(Duration(minutes: 1005 - i)),
            'entry $i',
            level: i % 3 == 0 ? LogLevel.error : LogLevel.info,
          );
        }

        final controller = fixture.controller();
        await controller.load();

        expect(controller.entries, hasLength(1005));
        expect(controller.multipleDays, isTrue);
        expect(controller.entries.first.text, 'entry 1004');
        expect(controller.entries.last.text, 'entry 0');
        expect(controller.rows.where((row) => row.isDay), hasLength(2));

        controller.setQuery('entry 1004');
        expect(controller.entries.single.text, 'entry 1004');
        controller.setQuery('');

        controller.setFilter(LogsFilter.error);
        expect(controller.entries.length, 335);
        controller.setFilter(LogsFilter.all);

        await controller.clear();
        expect(controller.entries, isEmpty);
        expect(await fixture.store.page(offset: 0, limit: null), isNotNull);
        expect(
          (await fixture.store.page(offset: 0, limit: null)).entries,
          isEmpty,
        );

        final restarted = LogsController(
          logger: fixture.restartLogger(),
          now: () => diagnosticsNow,
        );
        await restarted.load();
        expect(restarted.entries, isEmpty);
        expect(restarted.state, LogsPageState.empty);
      },
    );
  });
}
