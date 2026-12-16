// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/band_alert_patterns/bindings/band_alert_patterns_binding.dart';
import 'package:heliolytics/app/modules/band_alert_patterns/controllers/band_alert_patterns_controller.dart';
import 'package:heliolytics/app/modules/band_alert_patterns/views/band_alert_patterns_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../core/support/component_harness.dart';
import '../modules/band_alert_patterns/band_alert_patterns_test_support.dart';

void main() {
  setUpAll(() async {
    registerPatternFallbacks();
    await loadOpenPencilFonts();
  });
  tearDown(resetGetx);

  test('the two pattern routes are named and carry the binding', () {
    expect(Routes.bandAlertAppPattern, '/strap/band-alerts/app-pattern');
    expect(Routes.bandAlertCallPattern, '/strap/band-alerts/call-pattern');
    for (final route in [
      Routes.bandAlertAppPattern,
      Routes.bandAlertCallPattern,
    ]) {
      expect(
        AppPages.pages.firstWhere((p) => p.name == route).binding,
        isA<BandAlertPatternsBinding>(),
      );
    }
  });

  testWidgets('the app route opens WhatsApp over the binding', (tester) async {
    PatternFixture().putServicesOnly();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          GetPage<void>(
            name: Routes.bandAlertAppPattern,
            page: AppPages.pages
                .firstWhere((p) => p.name == Routes.bandAlertAppPattern)
                .page,
            binding: BandAlertPatternsBinding(),
          ),
        ],
      ),
    );
    await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

    Get.toNamed<void>(Routes.bandAlertAppPattern);
    await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(BandAlertPatternsView), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(Get.find<BandAlertPatternsController>().slot, PatternSlot.whatsApp);
    expect(
      Get.find<BandAlertPatternsController>().packageId,
      BandAlertPatternsController.whatsAppPackage,
    );
  });

  testWidgets('the app route carries the package argument', (tester) async {
    final fixture = PatternFixture();
    fixture.putServicesOnly();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          GetPage<void>(
            name: Routes.bandAlertAppPattern,
            page: AppPages.pages
                .firstWhere((p) => p.name == Routes.bandAlertAppPattern)
                .page,
            binding: BandAlertPatternsBinding(),
          ),
        ],
      ),
    );
    await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

    Get.toNamed<void>(
      Routes.bandAlertAppPattern,
      arguments: 'org.telegram.messenger',
    );
    await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

    final controller = Get.find<BandAlertPatternsController>();
    expect(controller.packageId, 'org.telegram.messenger');
    expect(controller.packageLabel, 'Telegram');
    expect(find.text('Telegram'), findsOneWidget);

    controller.setStep(1, '400');
    await controller.save();
    verify(
      () => fixture.appPatterns.setPattern('org.telegram.messenger', any()),
    ).called(1);
  });

  testWidgets('the call route opens Calls over the binding', (tester) async {
    PatternFixture(slot: PatternSlot.call).putServicesOnly();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          GetPage<void>(
            name: Routes.bandAlertCallPattern,
            page: AppPages.pages
                .firstWhere((p) => p.name == Routes.bandAlertCallPattern)
                .page,
            binding: BandAlertPatternsBinding(),
          ),
        ],
      ),
    );
    await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

    Get.toNamed<void>(Routes.bandAlertCallPattern, arguments: PatternSlot.call);
    await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(BandAlertPatternsView), findsOneWidget);
    expect(find.text('Calls'), findsOneWidget);
    expect(Get.find<BandAlertPatternsController>().slot, PatternSlot.call);
  });
}
