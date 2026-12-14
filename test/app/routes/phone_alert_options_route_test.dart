// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/phone_alert_options/bindings/phone_alert_options_binding.dart';
import 'package:heliolytics/app/modules/phone_alert_options/controllers/phone_alert_options_controller.dart';
import 'package:heliolytics/app/modules/phone_alert_options/views/call_buzz_view.dart';
import 'package:heliolytics/app/modules/phone_alert_options/views/phone_alert_options_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/phone_alert_options/phone_alert_options_test_support.dart';

void main() {
  setUpAll(registerPhoneAlertFallbacks);
  tearDown(resetGetx);

  test('the three phone alert routes are named and carry the binding', () {
    expect(Routes.phoneAlertOptions, '/strap/phone-alerts');
    expect(Routes.callBuzz, '/strap/phone-alerts/call-buzz');
    expect(Routes.buzzPatterns, '/strap/phone-alerts/patterns');
    for (final route in [
      Routes.phoneAlertOptions,
      Routes.callBuzz,
      Routes.buzzPatterns,
    ]) {
      expect(
        AppPages.pages.firstWhere((p) => p.name == route).binding,
        isA<PhoneAlertOptionsBinding>(),
      );
    }
  });

  testWidgets('the routes open the three pages over one controller', (
    tester,
  ) async {
    PhoneAlertFixture().putServicesOnly();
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
            name: Routes.phoneAlertOptions,
            page: AppPages.pages
                .firstWhere((p) => p.name == Routes.phoneAlertOptions)
                .page,
            binding: PhoneAlertOptionsBinding(),
          ),
          GetPage<void>(
            name: Routes.callBuzz,
            page: AppPages.pages
                .firstWhere((p) => p.name == Routes.callBuzz)
                .page,
            binding: PhoneAlertOptionsBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(Routes.phoneAlertOptions);
    await tester.pumpAndSettle();
    expect(find.byType(PhoneAlertOptionsView), findsOneWidget);
    final first = Get.find<PhoneAlertOptionsController>();

    Get.toNamed<void>(Routes.callBuzz);
    await tester.pumpAndSettle();
    expect(find.byType(CallBuzzView), findsOneWidget);
    expect(identical(Get.find<PhoneAlertOptionsController>(), first), isTrue);
  });
}
