// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/band_alerts_config.dart';
import 'package:heliolytics/app/modules/band_alerts/bindings/band_alerts_binding.dart';
import 'package:heliolytics/app/modules/band_alerts/views/allowed_apps_view.dart';
import 'package:heliolytics/app/modules/band_alerts/views/band_alerts_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../core/support/component_harness.dart';
import '../modules/band_alerts/band_alerts_test_support.dart';

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  test('Band alerts and Allowed apps are named and carry the binding', () {
    expect(Routes.bandAlerts, '/strap/band-alerts');
    expect(Routes.allowedApps, '/strap/band-alerts/apps');
    expect(
      AppPages.pages.firstWhere((p) => p.name == Routes.bandAlerts).binding,
      isA<BandAlertsBinding>(),
    );
    expect(
      AppPages.pages.firstWhere((p) => p.name == Routes.allowedApps).binding,
      isA<BandAlertsBinding>(),
    );
    expect(
      AppPages.pages.map((p) => p.name),
      isNot(contains('/settings/band-alerts/call-pattern')),
      reason: 'the legacy call pattern route is deleted',
    );
    expect(
      AppPages.pages.map((p) => p.name),
      isNot(contains('/settings/band-alerts/pattern')),
      reason: 'the legacy app pattern route is deleted',
    );
  });

  testWidgets('Band alerts opens Allowed apps through the route', (
    tester,
  ) async {
    final fixture = BandAlertsFixture(
      alerts: stateWith(
        config: const BandAlertsConfig(
          allowedPackages: {'com.whatsapp', 'org.telegram.messenger'},
        ),
      ),
    );
    fixture.put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);

    GetPage<void> pageFor(String name) => GetPage<void>(
      name: name,
      page: AppPages.pages.firstWhere((p) => p.name == name).page,
      binding: AppPages.pages.firstWhere((p) => p.name == name).binding,
    );

    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: Routes.bandAlerts,
        getPages: [pageFor(Routes.bandAlerts), pageFor(Routes.allowedApps)],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BandAlertsView), findsOneWidget);

    await tester.tap(find.text('Allowed apps').last);
    await tester.pumpAndSettle();

    expect(find.byType(AllowedAppsView), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    verify(() => fixture.alerts.start()).called(1);
  });
}
