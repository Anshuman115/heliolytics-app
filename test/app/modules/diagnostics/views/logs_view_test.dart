// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:talker/talker.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/diagnostics/controllers/logs_controller.dart';
import 'package:heliolytics/app/modules/diagnostics/views/logs_view.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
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

List<TalkerData> _populated() => [
  logData(
    diagnosticsNow.subtract(const Duration(minutes: 24)),
    '[dump] dump finished',
    LogLevel.info,
  ),
  logData(
    diagnosticsNow.subtract(const Duration(minutes: 26)),
    '[link] link ready',
    LogLevel.info,
  ),
  logData(
    diagnosticsNow.subtract(const Duration(minutes: 44)),
    '[pattern] pattern no reply',
    LogLevel.error,
  ),
  logData(
    diagnosticsNow.subtract(const Duration(minutes: 110)),
    '[ble] ble drop',
    LogLevel.warning,
  ),
];

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('empty shows the empty card and diagnostics entry', (
      tester,
    ) async {
      final controller = (await tester.runAsync(() => LogsFixture().loaded()))!;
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

      await tester.tap(find.text('Open diagnostics'));
      await tester.pumpAndSettle();
      expect(find.text('diagnostics page'), findsOneWidget);
    });

    testWidgets('populated shows rows, search and newest first', (
      tester,
    ) async {
      final controller = (await tester.runAsync(
        () => LogsFixture(history: _populated()).loaded(),
      ))!;
      await _pump(tester, controller, mode: mode);

      expect(find.text('4'), findsOneWidget);
      expect(find.text('entries'), findsOneWidget);
      expect(find.text('Today · newest first'), findsOneWidget);
      expect(find.text('Search logs'), findsNothing);
      expect(find.text('dump finished'), findsOneWidget);
      expect(find.text('INFO'), findsWidgets);
      expect(find.text('pattern no reply'), findsOneWidget);
      expect(find.text('ERROR'), findsOneWidget);
      expect(find.text('ble drop'), findsOneWidget);
      expect(find.text('WARN'), findsOneWidget);
      expect(find.text('newest first'), findsOneWidget);
    });

    testWidgets('the Warn chip keeps warnings only', (tester) async {
      final controller = (await tester.runAsync(
        () => LogsFixture(history: _populated()).loaded(),
      ))!;
      await _pump(tester, controller, mode: mode);

      await tester.tap(find.text('Warn'));
      await tester.pumpAndSettle();

      expect(find.text('ble drop'), findsOneWidget);
      expect(find.text('dump finished'), findsNothing);
      expect(find.text('pattern no reply'), findsNothing);
    });

    testWidgets('the Error chip keeps errors', (tester) async {
      final controller = (await tester.runAsync(
        () => LogsFixture(history: _populated()).loaded(),
      ))!;
      await _pump(tester, controller, mode: mode);

      await tester.tap(find.text('Error'));
      await tester.pumpAndSettle();

      expect(find.text('pattern no reply'), findsOneWidget);
      expect(find.text('dump finished'), findsNothing);
    });

    testWidgets('clear empties the list and shows the empty card', (
      tester,
    ) async {
      final fixture = LogsFixture(history: _populated());
      final controller = (await tester.runAsync(() => fixture.loaded()))!;
      await _pump(tester, controller, mode: mode);

      await tester.tap(find.byIcon(TdIcons.trash2));
      await tester.pumpAndSettle();

      verify(() => fixture.talker.cleanHistory()).called(1);
      expect(find.text('Nothing logged yet'), findsWidgets);
      expect(find.text('dump finished'), findsNothing);
    });

    testWidgets('a second clear call while one runs shares it', (tester) async {
      final fixture = LogsFixture(history: _populated());
      final controller = (await tester.runAsync(() => fixture.loaded()))!;
      await _pump(tester, controller, mode: mode);

      final first = controller.clear();
      final second = controller.clear();
      await first;

      expect(identical(first, second), isTrue);
      verify(() => fixture.talker.cleanHistory()).called(1);
    });
  }
}
