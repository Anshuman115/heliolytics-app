// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/modules/settings_hub/views/settings_hub_copy.dart';
import 'package:heliolytics/modules/settings_hub/views/settings_hub_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../settings_hub_test_support.dart';

Future<void> _pump(WidgetTester tester, SettingsHubFixture fixture) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(TdMode.light, TdDayState.on, const SettingsHubView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  tearDown(resetGetx);

  testWidgets('the list draws the rows, the version and the all-set note', (
    tester,
  ) async {
    await _pump(tester, SettingsHubFixture.list());

    expect(find.text(SettingsHubCopy.allSet), findsOneWidget);
    expect(find.text(SettingsHubCopy.subAllSet), findsOneWidget);
    expect(find.text(SettingsHubCopy.heartRateZones), findsOneWidget);
    expect(find.text('Max 185 \u00b7 manual'), findsOneWidget);
    expect(find.text(SettingsHubCopy.dataDump), findsOneWidget);
    expect(find.text(SettingsHubCopy.dataDumpValue), findsOneWidget);
    expect(
      find.text(
        SettingsHubCopy.preferencesValue(
          units: 'metric',
          timeFormat: '24h',
          weekStart: 'monday',
        ),
      ),
      findsOneWidget,
    );
    expect(find.text('v1.0.2'), findsOneWidget);
    expect(find.text(SettingsHubCopy.helpValue), findsOneWidget);
    expect(find.text(SettingsHubCopy.noteAllSet), findsOneWidget);
    expect(find.text(SettingsHubCopy.noteLoading), findsNothing);
  });

  testWidgets('the preferences subtitle follows all saved display choices', (
    tester,
  ) async {
    final fixture = SettingsHubFixture.list();
    await _pump(tester, fixture);

    await fixture.display.apply(
      units: 'imperial',
      timeFormat: '12h',
      weekStart: 'sunday',
    );
    await tester.pump();

    expect(
      find.text(
        SettingsHubCopy.preferencesValue(
          units: 'imperial',
          timeFormat: '12h',
          weekStart: 'sunday',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        SettingsHubCopy.preferencesValue(
          units: 'metric',
          timeFormat: '24h',
          weekStart: 'monday',
        ),
      ),
      findsNothing,
    );
  });

  testWidgets('a pending profile draws the loading skeletons', (tester) async {
    await _pump(tester, SettingsHubFixture.loading());

    expect(find.text(SettingsHubCopy.subReading), findsOneWidget);
    expect(find.text(SettingsHubCopy.preferences), findsOneWidget);
    expect(find.text(SettingsHubCopy.about), findsOneWidget);
    expect(find.text(SettingsHubCopy.noteLoading), findsOneWidget);
    for (final row in tester.widgetList<TdAreaRow>(find.byType(TdAreaRow))) {
      expect(row.onTap, isNotNull, reason: row.label);
      expect(
        row.loading,
        row.label == SettingsHubCopy.preferences ||
            row.label == SettingsHubCopy.heartRateZones,
        reason: row.label,
      );
    }
  });

  testWidgets('zones that did not load are not shown as absent', (
    tester,
  ) async {
    final fixture = SettingsHubFixture.list();
    when(
      () => fixture.hrZones.resolve(),
    ).thenAnswer((_) async => throw Exception('down'));
    await _pump(tester, fixture);

    expect(find.text(SettingsHubCopy.notLoaded), findsOneWidget);
  });

  testWidgets('a pending fix draws the warning word and note', (tester) async {
    await _pump(tester, SettingsHubFixture.warning());

    expect(find.text(SettingsHubCopy.fixOne), findsOneWidget);
    expect(find.text(SettingsHubCopy.preferences), findsWidgets);
    expect(find.text(SettingsHubCopy.noteOneFix), findsOneWidget);
  });

  testWidgets('a failed preferences read is named and can be retried', (
    tester,
  ) async {
    final fixture = SettingsHubFixture.list();
    when(
      () => fixture.profile.fetchProfile(),
    ).thenAnswer((_) async => throw Exception('down'));
    await _pump(tester, fixture);

    expect(find.text(SettingsHubCopy.subPreferences), findsWidgets);
    await tester.tap(find.text(SettingsHubCopy.retry));
    await tester.pumpAndSettle();
    verify(() => fixture.profile.fetchProfile()).called(2);
  });

  testWidgets('a saved copy draws the offline banner and note', (tester) async {
    await _pump(tester, SettingsHubFixture.offline());

    expect(find.text(SettingsHubCopy.saved), findsOneWidget);
    expect(find.text(SettingsHubCopy.offlineTitle), findsOneWidget);
    expect(find.text(SettingsHubCopy.offlineSub), findsOneWidget);
    expect(find.text(SettingsHubCopy.retry), findsOneWidget);
    expect(find.text(SettingsHubCopy.noteOffline), findsOneWidget);
  });

  testWidgets(
    'the Heart-rate zones row opens Heart zones and refreshes on return',
    (tester) async {
      final fixture = SettingsHubFixture.list();
      var resolves = 0;
      when(() => fixture.hrZones.resolve()).thenAnswer((_) async {
        resolves++;
        return resolves == 1
            ? const HrZoneProfile(maxHr: 185, source: MaxHrSource.manual)
            : const HrZoneProfile(maxHr: 170, source: MaxHrSource.learned);
      });
      fixture.put();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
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
              name: Routes.hrZones,
              page: () => const Text('zones page'),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Max 185 \u00b7 manual'), findsOneWidget);

      await tester.tap(find.text(SettingsHubCopy.heartRateZones));
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.hrZones);
      expect(find.text('zones page'), findsOneWidget);

      Get.back<void>();
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.settings);
      expect(resolves, 2);
      expect(find.text('Max 170 \u00b7 learned'), findsOneWidget);
    },
  );

  testWidgets('the Data dump row opens the page from Settings', (tester) async {
    SettingsHubFixture.list().put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: Routes.settings,
        getPages: [
          GetPage<void>(
            name: Routes.settings,
            page: () => const SettingsHubView(),
          ),
          GetPage<void>(name: Routes.dataDump, page: () => const Text('dump')),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(SettingsHubCopy.dataDump));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.dataDump);
    expect(Get.arguments, DataDumpOrigin.settings);
  });
}
