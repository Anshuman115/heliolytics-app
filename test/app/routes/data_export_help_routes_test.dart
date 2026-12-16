// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/data_export/bindings/data_export_binding.dart';
import 'package:heliolytics/app/modules/data_export/views/data_export_view.dart';
import 'package:heliolytics/app/modules/help/bindings/help_binding.dart';
import 'package:heliolytics/app/modules/help/views/help_view.dart';
import 'package:heliolytics/app/modules/settings_hub/views/settings_hub_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/data_export/data_export_view_support.dart';
import '../modules/help/help_view_support.dart';
import '../modules/settings_hub/settings_hub_test_support.dart';

import '../core/support/component_harness.dart';

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  test('the two pages are named and carry their bindings', () {
    expect(Routes.dataExport, '/you/settings/data-export');
    expect(Routes.help, '/you/settings/help');

    GetPage<void> pageFor(String name) =>
        AppPages.pages.firstWhere((page) => page.name == name);

    expect(pageFor(Routes.dataExport).binding, isA<DataExportBinding>());
    expect(pageFor(Routes.help).binding, isA<HelpBinding>());
  });

  testWidgets('the Settings hub Help row opens Help', (tester) async {
    SettingsHubFixture.list().put();
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: Routes.settings,
        getPages: [
          GetPage<void>(
            name: Routes.settings,
            page: () => const SettingsHubView(),
          ),
          GetPage<void>(name: Routes.help, page: () => const Text('help page')),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Help'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.help);
    expect(find.text('help page'), findsOneWidget);
  });

  testWidgets('the Data export route opens the page', (tester) async {
    tester.view.physicalSize = const Size(720, 2000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final fixture = DataExportViewFixture.rangePicker();
    fixture.put();
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: Routes.dataExport,
        getPages: [
          GetPage<void>(
            name: Routes.dataExport,
            page: () => const DataExportView(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.dataExport);
    expect(find.text('Export data'), findsOneWidget);
  });

  testWidgets('the Help route opens the page', (tester) async {
    tester.view.physicalSize = const Size(720, 2000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    final fixture = HelpViewFixture.dots();
    fixture.put();
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: Routes.help,
        getPages: [
          GetPage<void>(name: Routes.help, page: () => const HelpView()),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.help);
    expect(find.text('Read the dots'), findsOneWidget);
  });
}
