import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:talker/talker.dart';

import 'package:heliolytics/app/modules/diagnostics/controllers/logs_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../diagnostics_test_support.dart';

void main() {
  tearDown(resetGetx);

  group('reading entries', () {
    test('no entries is the empty state', () async {
      final controller = await LogsFixture().loaded();

      expect(controller.entries, isEmpty);
      expect(controller.state, LogsPageState.empty);
    });

    test(
      'live history entries give the populated state, newest first',
      () async {
        final controller = await LogsFixture(
          history: [
            logData(diagnosticsNow, '[sync] older', LogLevel.info),
            logData(
              diagnosticsNow.add(const Duration(minutes: 1)),
              '[dump] newer',
              LogLevel.warning,
            ),
          ],
        ).loaded();

        expect(controller.state, LogsPageState.populated);
        expect(controller.entries.map((e) => e.text), ['newer', 'older']);
      },
    );

    test('stored lines are read when the history is empty', () async {
      final controller = await LogsFixture(
        lines: [storedLine(diagnosticsNow, '[sync] from disk'), 'not json'],
      ).loaded();

      expect(controller.entries.single.text, 'from disk');
      expect(controller.entries.single.level, LogLevel.info);
    });

    test('only today is listed', () async {
      final yesterday = diagnosticsNow.subtract(const Duration(days: 1));
      final controller = await LogsFixture(
        history: [
          logData(yesterday, '[sync] old day', LogLevel.info),
          logData(diagnosticsNow, '[sync] today', LogLevel.info),
        ],
      ).loaded();

      expect(controller.entries.map((e) => e.text), ['today']);
    });

    test('a read failure leaves an empty list, not a crash', () async {
      final fixture = LogsFixture();
      when(() => fixture.talker.history).thenThrow(Exception('bad'));
      when(() => fixture.logger.readAllLines()).thenThrow(Exception('disk'));
      final controller = await fixture.loaded();

      expect(controller.entries, isEmpty);
      expect(controller.state, LogsPageState.empty);
    });

    test('a stale read never replaces a newer one', () async {
      final fixture = LogsFixture();
      // The first read holds, the second returns at once.
      var call = 0;
      when(() => fixture.logger.readAllLines()).thenAnswer((_) async {
        call++;
        if (call == 1) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          return [storedLine(diagnosticsNow, '[sync] stale')];
        }
        return [storedLine(diagnosticsNow, '[sync] fresh')];
      });
      final controller = fixture.build();

      final first = controller.load();
      await controller.load();
      await first;

      expect(controller.entries.single.text, 'fresh');
    });
  });

  group('filters', () {
    LogsFixture mixed() => LogsFixture(
      history: [
        logData(diagnosticsNow, '[sync] plain', LogLevel.info),
        logData(diagnosticsNow, '[ble] drop', LogLevel.warning),
        logData(diagnosticsNow, '[ble] lost', LogLevel.error),
        logData(diagnosticsNow, '[ble] fatal', LogLevel.critical),
      ],
    );

    test('all keeps every line and is the start chip', () async {
      final controller = await mixed().loaded();

      expect(controller.filter.value, LogsFilter.all);
      expect(controller.entries.length, 4);
      expect(controller.countFor(LogsFilter.all), 4);
    });

    test('info keeps only info', () async {
      final controller = await mixed().loaded();

      controller.setFilter(LogsFilter.info);

      expect(controller.entries.single.text, 'plain');
    });

    test('warn keeps only warnings', () async {
      final controller = await mixed().loaded();

      controller.setFilter(LogsFilter.warning);

      expect(controller.entries.single.text, 'drop');
    });

    test('error keeps errors and criticals', () async {
      final controller = await mixed().loaded();

      controller.setFilter(LogsFilter.error);

      expect(controller.entries.map((e) => e.text), ['fatal', 'lost']);
    });

    test('a chip with no entries shows the empty state', () async {
      final controller = await LogsFixture(
        history: [logData(diagnosticsNow, '[sync] plain', LogLevel.info)],
      ).loaded();

      controller.setFilter(LogsFilter.error);

      expect(controller.state, LogsPageState.empty);
    });
  });

  group('clear', () {
    test('clears the history and the list', () async {
      final fixture = LogsFixture(
        history: [logData(diagnosticsNow, '[sync] plain', LogLevel.info)],
      );
      final controller = await fixture.loaded();

      await controller.clear();

      verify(() => fixture.talker.cleanHistory()).called(1);
      expect(controller.entries, isEmpty);
      expect(controller.state, LogsPageState.empty);
      expect(controller.clearing.value, isFalse);
    });

    test('a second tap while one runs shares it', () async {
      final fixture = LogsFixture(
        history: [logData(diagnosticsNow, '[sync] plain', LogLevel.info)],
      );
      final controller = await fixture.loaded();

      final first = controller.clear();
      final second = controller.clear();
      await first;
      await second;

      verify(() => fixture.talker.cleanHistory()).called(1);
    });

    test('a failure keeps the entries and reports why', () async {
      final fixture = LogsFixture(
        history: [logData(diagnosticsNow, '[sync] plain', LogLevel.info)],
      );
      when(() => fixture.talker.cleanHistory()).thenThrow(Exception('disk'));
      final controller = await fixture.loaded();

      await controller.clear();

      expect(controller.entries.length, 1);
      expect(controller.clearError.value, contains('disk'));
      expect(controller.clearing.value, isFalse);
    });
  });
}
