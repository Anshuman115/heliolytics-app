// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/appearance/bindings/appearance_binding.dart';
import 'package:heliolytics/app/modules/backup/bindings/backup_binding.dart';
import 'package:heliolytics/app/modules/preferences/bindings/preferences_binding.dart';
import 'package:heliolytics/app/modules/preferences/views/preferences_view.dart';
import 'package:heliolytics/app/modules/settings_hub/bindings/settings_hub_binding.dart';
import 'package:heliolytics/app/modules/settings_hub/views/settings_hub_view.dart';
import 'package:heliolytics/app/modules/you/views/you_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/preferences/preferences_test_support.dart';
import '../modules/settings_hub/settings_hub_test_support.dart';
import '../modules/you/you_test_support.dart';

void main() {
  tearDown(resetGetx);

  test('the three pages are named and carry their bindings', () {
    expect(Routes.settings, '/you/settings');
    expect(Routes.preferences, '/you/settings/preferences');
    expect(Routes.appearance, '/you/settings/appearance');
    expect(Routes.backup, '/you/settings/backup');

    GetPage<void> pageFor(String name) =>
        AppPages.pages.firstWhere((page) => page.name == name);

    expect(pageFor(Routes.settings).binding, isA<SettingsHubBinding>());
    expect(pageFor(Routes.preferences).binding, isA<PreferencesBinding>());
    expect(pageFor(Routes.appearance).binding, isA<AppearanceBinding>());
    expect(pageFor(Routes.backup).binding, isA<BackupBinding>());
  });

  testWidgets('the You gear opens the Settings hub', (tester) async {
    YouFixture.loaded().put();
    SettingsHubFixture.list().put();
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const YouView()),
          GetPage<void>(
            name: Routes.settings,
            page: () => const SettingsHubView(),
            binding: SettingsHubBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(TdIcons.settings));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.settings);
    expect(find.byType(SettingsHubView), findsOneWidget);
  });

  testWidgets('the Preferences row opens the Preferences page', (tester) async {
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
          GetPage<void>(
            name: Routes.preferences,
            page: () => const Text('preferences page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Preferences'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.preferences);
    expect(find.text('preferences page'), findsOneWidget);
  });

  testWidgets('the Appearance row opens the Appearance page', (tester) async {
    PreferencesFixture.unitsMetric().put();
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: Routes.preferences,
        getPages: [
          GetPage<void>(
            name: Routes.preferences,
            page: () => const PreferencesView(),
          ),
          GetPage<void>(
            name: Routes.appearance,
            page: () => const Text('appearance page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.appearance);
    expect(find.text('appearance page'), findsOneWidget);
  });

  testWidgets('the Data row reads the backup and opens it', (tester) async {
    final fixture = SettingsHubFixture.list();
    var reads = 0;
    when(() => fixture.exports.status(any())).thenAnswer((_) async {
      reads++;
      return goodBackupJob();
    });
    fixture.put();
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: Routes.settings,
        getPages: [
          GetPage<void>(
            name: Routes.settings,
            page: () => const SettingsHubView(),
          ),
          GetPage<void>(
            name: Routes.backup,
            page: () => const Text('backup page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Backed up'), findsOneWidget);

    await tester.tap(find.text('Data'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.backup);
    expect(find.text('backup page'), findsOneWidget);

    final beforeReturn = reads;
    Get.back<void>();
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.settings);
    expect(reads, greaterThan(beforeReturn));
  });
}
