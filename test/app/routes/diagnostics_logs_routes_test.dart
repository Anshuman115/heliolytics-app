// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/diagnostics/bindings/diagnostics_binding.dart';
import 'package:heliolytics/app/modules/diagnostics/bindings/logs_binding.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/diagnostics/controllers/diagnostics_controller.dart';
import 'package:heliolytics/app/modules/diagnostics/views/diagnostics_view.dart';
import 'package:heliolytics/app/modules/diagnostics/views/logs_view.dart';
import 'package:heliolytics/app/modules/you/views/you_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../core/support/component_harness.dart';
import '../modules/diagnostics/diagnostics_test_support.dart';
import '../modules/you/you_test_support.dart';

void main() {
  setUpAll(() {
    loadOpenPencilFonts();
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(MockLink());
    registerFallbackValue(VibrationSlot.appAlerts);
    registerFallbackValue(DiagnosticsController.testPattern);
  });
  tearDown(resetGetx);

  test('Diagnostics and Logs are named and carry their bindings', () {
    expect(Routes.settingsDiagnostics, '/strap/diagnostics');
    expect(Routes.settingsLogs, '/strap/logs');

    GetPage<void> pageFor(String name) =>
        AppPages.pages.firstWhere((page) => page.name == name);

    expect(
      pageFor(Routes.settingsDiagnostics).binding,
      isA<DiagnosticsBinding>(),
    );
    expect(pageFor(Routes.settingsLogs).binding, isA<LogsBinding>());
  });

  testWidgets('the You Diagnostics row opens Diagnostics', (tester) async {
    YouFixture.loaded().put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const YouView()),
          GetPage<void>(
            name: Routes.settingsDiagnostics,
            page: () => const Text('diagnostics page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Diagnostics').last);
    await tester.tap(find.text('Diagnostics').last);
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.settingsDiagnostics);
    expect(find.text('diagnostics page'), findsOneWidget);
  });

  testWidgets('the You Logs row opens Logs', (tester) async {
    YouFixture.loaded().put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const YouView()),
          GetPage<void>(
            name: Routes.settingsLogs,
            page: () => const Text('logs page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Logs').last);
    await tester.tap(find.text('Logs').last);
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.settingsLogs);
    expect(find.text('logs page'), findsOneWidget);
  });

  testWidgets('the Diagnostics header opens Logs', (tester) async {
    (await tester.runAsync(() => DiagnosticsFixture().loaded()))!;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: Routes.settingsDiagnostics,
        getPages: [
          GetPage<void>(
            name: Routes.settingsDiagnostics,
            page: () => const DiagnosticsView(),
          ),
          GetPage<void>(
            name: Routes.settingsLogs,
            page: () => const Text('logs page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    // The header action carries the Logs tooltip.
    await tester.tap(find.byTooltip('Logs'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.settingsLogs);
    expect(find.text('logs page'), findsOneWidget);
  });

  testWidgets('the Logs empty Open diagnostics opens Diagnostics', (
    tester,
  ) async {
    (await tester.runAsync(() => LogsFixture().loaded()))!;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: Routes.settingsLogs,
        getPages: [
          GetPage<void>(
            name: Routes.settingsLogs,
            page: () => const LogsView(),
          ),
          GetPage<void>(
            name: Routes.settingsDiagnostics,
            page: () => const Text('diagnostics page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open diagnostics'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.settingsDiagnostics);
    expect(find.text('diagnostics page'), findsOneWidget);
  });
}
