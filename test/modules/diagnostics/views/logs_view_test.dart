// ignore_for_file: deprecated_member_use

import 'package:heliolytics/core/widgets/components/td_skeleton.dart';
import 'package:heliolytics/core/logging/log_record.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:talker/talker.dart';

import 'package:heliolytics/core/logging/log_exporter.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/diagnostics/controllers/logs_controller.dart';
import 'package:heliolytics/modules/diagnostics/views/logs_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../diagnostics_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  LogsController controller, {
  TdMode mode = TdMode.light,
  List<GetPage<dynamic>> pages = const [],
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GetMaterialApp(
      theme: ThemeData(),
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const LogsView()),
      ),
      getPages: pages,
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

LogRecord _record(
  DateTime at,
  String message, {
  LogLevel level = LogLevel.info,
  required int sequence,
}) => LogRecord(at: at, message: message, level: level, sequence: sequence);

List<LogRecord> _history() => [
  _record(
    DateTime.utc(2026, 11, 30, 6, 36),
    '[dump] Workouts · 43 pages\n3.38 MB read in 163 s',
    sequence: 8,
  ),
  _record(
    DateTime.utc(2026, 11, 30, 6, 34),
    '[pattern] pattern sent',
    sequence: 7,
  ),
  _record(
    DateTime.utc(2026, 11, 30, 6, 34),
    '[pattern] pattern no reply',
    level: LogLevel.error,
    sequence: 6,
  ),
  _record(DateTime.utc(2026, 11, 30, 6, 33), '[link] link ready', sequence: 5),
  _record(DateTime.utc(2026, 11, 30, 6, 28), '[sync] sync 12m', sequence: 4),
  _record(
    DateTime.utc(2026, 11, 29, 6, 10),
    '[ble] ble drop',
    level: LogLevel.warning,
    sequence: 3,
  ),
  _record(DateTime.utc(2026, 11, 29, 5, 42), '[auth] auth ok', sequence: 2),
  _record(DateTime.utc(2026, 11, 29, 5, 24), '[dump] share saved', sequence: 1),
];

List<LogRecord> _today() => [
  _record(
    diagnosticsNow.subtract(const Duration(minutes: 24)),
    '[dump] dump finished',
    sequence: 4,
  ),
  _record(
    diagnosticsNow.subtract(const Duration(minutes: 26)),
    '[link] link ready',
    sequence: 3,
  ),
  _record(
    diagnosticsNow.subtract(const Duration(minutes: 44)),
    '[pattern] pattern no reply',
    level: LogLevel.error,
    sequence: 2,
  ),
  _record(
    diagnosticsNow.subtract(const Duration(minutes: 110)),
    '[ble] ble drop',
    level: LogLevel.warning,
    sequence: 1,
  ),
];

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('empty shows the empty card and diagnostics entry', (
      tester,
    ) async {
      final fixture = LogsFixture();
      addTearDown(fixture.dispose);
      final controller = (await tester.runAsync(fixture.loaded))!;
      await _pump(
        tester,
        controller,
        mode: mode,
        pages: [
          GetPage<void>(
            name: Routes.settingsDiagnostics,
            page: () => const Text('diagnostics page'),
          ),
        ],
      );

      expect(find.text('Logs'), findsOneWidget);
      expect(find.text('0'), findsOneWidget);
      expect(find.text('empty'), findsOneWidget);
      expect(find.text('Nothing logged yet'), findsWidgets);
      expect(find.text('Run a test or sync.'), findsOneWidget);
      expect(find.text('Open diagnostics'), findsOneWidget);
      expect(find.text('quiet day'), findsOneWidget);
      expect(find.text('Export all'), findsNothing);
      expect(find.byType(TextField), findsNothing);

      await tester.tap(find.text('Open diagnostics'));
      await tester.pumpAndSettle();
      expect(find.text('diagnostics page'), findsOneWidget);
    });

    testWidgets('all days show IST date sections, search and export', (
      tester,
    ) async {
      final fixture = LogsFixture(entries: _history());
      addTearDown(fixture.dispose);
      final controller = (await tester.runAsync(fixture.loaded))!;
      await _pump(tester, controller, mode: mode);

      expect(find.text('8'), findsOneWidget);
      expect(find.text('entries'), findsOneWidget);
      expect(find.text('All days · newest first'), findsOneWidget);
      expect(find.text('Export all'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('30 Nov'), findsOneWidget);
      expect(find.text('29 Nov'), findsOneWidget);
      expect(find.text('pattern no reply'), findsOneWidget);
      expect(find.text('ERROR'), findsOneWidget);
      expect(find.text('ble drop'), findsOneWidget);
      expect(find.text('WARN'), findsOneWidget);
      expect(find.text('tap a row for details'), findsOneWidget);
      expect(find.textContaining('Workouts · 43 pages'), findsOneWidget);
    });

    testWidgets('one day keeps the today sub and no date header', (
      tester,
    ) async {
      final fixture = LogsFixture(entries: _today());
      addTearDown(fixture.dispose);
      final controller = (await tester.runAsync(fixture.loaded))!;
      await _pump(tester, controller, mode: mode);

      expect(find.text('Today · newest first'), findsOneWidget);
      expect(find.text('30 Nov'), findsNothing);
      expect(find.text('newest first'), findsOneWidget);
      expect(find.text('Export all'), findsOneWidget);
    });

    testWidgets('search filters historic rows and resets from the card', (
      tester,
    ) async {
      final fixture = LogsFixture(entries: _history());
      addTearDown(fixture.dispose);
      final controller = (await tester.runAsync(fixture.loaded))!;
      await _pump(tester, controller, mode: mode);

      await tester.enterText(find.byType(TextField), 'pattern');
      await tester.pump();

      expect(find.text('pattern sent'), findsOneWidget);
      expect(find.text('pattern no reply'), findsOneWidget);
      expect(find.text('ble drop'), findsNothing);

      await tester.enterText(find.byType(TextField), 'nothing matches');
      await tester.pump();

      expect(find.text('No logs match'), findsOneWidget);
      expect(find.text('Try a different search or filter.'), findsOneWidget);
      expect(find.text('Nothing logged yet'), findsNothing);
      expect(find.text('Open diagnostics'), findsNothing);

      await tester.tap(find.text('Clear filters'));
      await tester.pump();

      expect(find.text('ble drop'), findsOneWidget);
      expect(find.text('No logs match'), findsNothing);
    });

    testWidgets('the Warn chip filters and the no-results card is distinct', (
      tester,
    ) async {
      final fixture = LogsFixture(entries: _today());
      addTearDown(fixture.dispose);
      final controller = (await tester.runAsync(fixture.loaded))!;
      await _pump(tester, controller, mode: mode);

      await tester.tap(find.text('Warn'));
      await tester.pump();

      expect(find.text('ble drop'), findsOneWidget);
      expect(find.text('dump finished'), findsNothing);

      await tester.tap(find.text('Error'));
      await tester.pump();
      expect(find.text('pattern no reply'), findsOneWidget);
      expect(find.text('ble drop'), findsNothing);

      await tester.enterText(find.byType(TextField), 'no match at all');
      await tester.pump();
      expect(find.text('No logs match'), findsOneWidget);
      expect(find.text('Nothing logged yet'), findsNothing);
    });

    testWidgets('tapping a row expands its full persisted message', (
      tester,
    ) async {
      final message = '[sync] ${'very long detail ' * 20}';
      final fixture = LogsFixture(
        entries: [_record(diagnosticsNow, message, sequence: 1)],
      );
      addTearDown(fixture.dispose);
      final controller = (await tester.runAsync(fixture.loaded))!;
      await _pump(tester, controller, mode: mode);

      expect(find.byKey(const ValueKey('log-detail-1')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('log-row-1')));
      await tester.pump();

      expect(find.byKey(const ValueKey('log-detail-1')), findsOneWidget);
      expect(find.text(message), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('log-row-1')));
      await tester.pump();
      expect(find.byKey(const ValueKey('log-detail-1')), findsNothing);
    });

    testWidgets('1005 rows are lazy and search reaches an offscreen row', (
      tester,
    ) async {
      final fixture = LogsFixture(
        entries: [
          for (var i = 1004; i >= 0; i--)
            _record(diagnosticsNow, 'entry $i', sequence: i + 1),
        ],
      );
      addTearDown(fixture.dispose);
      final controller = (await tester.runAsync(fixture.loaded))!;
      await _pump(tester, controller, mode: mode);

      expect(controller.rows, hasLength(1005));
      expect(find.text('entry 1004'), findsOneWidget);
      expect(find.text('entry 0'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('entry 900'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
        maxScrolls: 50,
      );
      expect(find.text('entry 900'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'entry 0');
      await tester.pump();

      expect(find.byKey(const ValueKey('log-row-1')), findsOneWidget);
      expect(find.text('entry 1004'), findsNothing);
    });

    testWidgets('a live event appears under the current search and chip', (
      tester,
    ) async {
      final fixture = LogsFixture(entries: _today());
      addTearDown(fixture.dispose);
      final controller = (await tester.runAsync(fixture.loaded))!;
      await _pump(tester, controller, mode: mode);
      await tester.enterText(find.byType(TextField), 'live');
      await tester.pump();

      fixture.emit(
        _record(
          diagnosticsNow.add(const Duration(minutes: 1)),
          '[sync] live sync',
          sequence: 5,
        ),
      );
      // Live rows land in one microtask in the controller's own zone.
      await tester.runAsync(fixture.pump);
      await tester.pump();

      expect(find.text('live sync'), findsOneWidget);
      expect(find.text('dump finished'), findsNothing);

      await tester.enterText(find.byType(TextField), '');
      await tester.pump();
      await tester.tap(find.text('Error'));
      await tester.pump();
      fixture.emit(
        _record(
          diagnosticsNow.add(const Duration(minutes: 2)),
          '[sync] live error',
          level: LogLevel.error,
          sequence: 6,
        ),
      );
      // Live rows land in one microtask in the controller's own zone.
      await tester.runAsync(fixture.pump);
      await tester.pump();
      fixture.emit(
        _record(
          diagnosticsNow.add(const Duration(minutes: 3)),
          '[sync] live info',
          sequence: 7,
        ),
      );
      // Live rows land in one microtask in the controller's own zone.
      await tester.runAsync(fixture.pump);
      await tester.pump();

      expect(find.text('live error'), findsOneWidget);
      expect(find.text('live info'), findsNothing);
    });

    testWidgets('export all works with a filter and a failure banner retries', (
      tester,
    ) async {
      final fixture = LogsFixture(entries: _history());
      addTearDown(fixture.dispose);
      fixture.exportHandler = () async => LogExportResult(
        status: LogExportStatus.failed,
        entries: 8,
        error: StateError('share'),
      );
      final controller = (await tester.runAsync(fixture.loaded))!;
      await _pump(tester, controller, mode: mode);
      controller.setFilter(LogsFilter.error);
      await tester.pump();

      await tester.tap(find.text('Export all'));
      await tester.pump();
      expect(fixture.exportCalls, 1);
      expect(controller.exportFailed.value, isTrue);
      await tester.pumpAndSettle();

      expect(find.text('Export failed'), findsOneWidget);
      expect(find.text('Your logs are still here.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(fixture.exportCalls, 1);

      fixture.exportHandler = () async =>
          const LogExportResult(status: LogExportStatus.shared, entries: 8);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Export failed'), findsNothing);
      expect(fixture.exportCalls, 2);
      expect(find.text('pattern no reply'), findsOneWidget);
    });

    testWidgets('a cancelled export leaves no banner and keeps rows', (
      tester,
    ) async {
      final fixture = LogsFixture(entries: _history());
      addTearDown(fixture.dispose);
      fixture.exportHandler = () async =>
          const LogExportResult(status: LogExportStatus.cancelled, entries: 8);
      final controller = (await tester.runAsync(fixture.loaded))!;
      await _pump(tester, controller, mode: mode);

      await tester.tap(find.text('Export all'));
      await tester.pumpAndSettle();

      expect(find.text('Export failed'), findsNothing);
      expect(find.text('pattern sent'), findsOneWidget);
      expect(fixture.exportCalls, 1);
    });

    testWidgets('clear empties the list and keeps a failure for Retry', (
      tester,
    ) async {
      final fixture = LogsFixture(entries: _history());
      addTearDown(fixture.dispose);
      fixture.clearHandler = () async => throw StateError('disk');
      final controller = (await tester.runAsync(fixture.loaded))!;
      await _pump(tester, controller, mode: mode);

      await tester.tap(find.byIcon(TdIcons.trash2));
      await tester.pumpAndSettle();

      expect(fixture.clearCalls, 1);
      expect(controller.clearError.value, isNotNull);
      expect(find.text('Clear failed'), findsOneWidget);
      expect(find.text('Your logs are still here.'), findsOneWidget);
      expect(find.text('pattern sent'), findsOneWidget);

      fixture.clearHandler = null;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text('Clear failed'), findsNothing);
      expect(find.text('Nothing logged yet'), findsWidgets);
      expect(fixture.clearCalls, 2);
    });

    testWidgets('a failed store read shows the load card, not the empty path', (
      tester,
    ) async {
      final fixture = LogsFixture(
        pageFailed: true,
        pageError: StateError('unreadable'),
      );
      addTearDown(fixture.dispose);
      final controller = (await tester.runAsync(fixture.loaded))!;
      await _pump(tester, controller, mode: mode);

      expect(find.text("Logs didn't load"), findsOneWidget);
      expect(find.text('The stored logs could not be read.'), findsOneWidget);
      expect(find.text('Nothing logged yet'), findsNothing);
      expect(find.text('Open diagnostics'), findsNothing);
    });
  }

  testWidgets('an unread history is not called empty', (tester) async {
    final fixture = LogsFixture()
      ..feedHandler = () => Completer<LogFeed>().future;
    addTearDown(fixture.dispose);
    final controller = fixture.build();
    Get.put(controller);
    await _pump(tester, controller);

    expect(find.byType(TdSkeleton), findsOneWidget);
    expect(find.text('empty'), findsNothing);
  });
}
