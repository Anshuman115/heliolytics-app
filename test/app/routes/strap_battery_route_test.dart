// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/battery/battery_history_service.dart';
import 'package:heliolytics/app/data/services/strap/battery/strap_battery_reminder_service.dart';
import 'package:heliolytics/app/data/services/strap/strap_health_config_service.dart';
import 'package:heliolytics/app/modules/strap/views/strap_view.dart';
import 'package:heliolytics/app/modules/strap_battery/bindings/strap_battery_binding.dart';
import 'package:heliolytics/app/modules/strap_battery/views/strap_battery_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/strap/strap_test_support.dart';
import '../modules/strap_battery/strap_battery_test_support.dart';

void main() {
  tearDown(resetGetx);

  test('Battery is named and carries its binding', () {
    expect(Routes.strapBattery, '/strap/battery');
    expect(
      AppPages.pages.firstWhere((p) => p.name == Routes.strapBattery).binding,
      isA<StrapBatteryBinding>(),
    );
  });

  testWidgets('the route opens Battery over the binding services', (
    tester,
  ) async {
    final fixture = StrapBatteryFixture();
    // Binding services: put mocks so Get.find in binding resolves.
    Get.put<BandSessionService>(fixture.band, permanent: true);
    Get.put<BatteryHistoryService>(fixture.historyService, permanent: true);
    Get.put<AuthKeyStorage>(fixture.auth, permanent: true);
    Get.put<ConnectivityState>(fixture.connectivity, permanent: true);
    Get.put<StrapHealthConfigService>(fixture.health, permanent: true);
    Get.put<StrapBatteryReminderService>(
      fixture.reminderService,
      permanent: true,
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          GetPage<void>(
            name: Routes.strapBattery,
            page: AppPages.pages
                .firstWhere((p) => p.name == Routes.strapBattery)
                .page,
            binding: StrapBatteryBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    Get.toNamed<void>(Routes.strapBattery);
    await tester.pumpAndSettle();
    expect(find.byType(StrapBatteryView), findsOneWidget);
    expect(find.text('84'), findsOneWidget);
  });

  testWidgets('the Battery entry on the Strap page opens it', (tester) async {
    StrapFixture(
      initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
      healthState: healthReady(reported: 85, choice: 85),
    ).put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const StrapView(),
        getPages: [
          GetPage<void>(
            name: Routes.strapBattery,
            page: () => const Text('battery page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Battery'));
    await tester.tap(find.text('Battery'));
    await tester.pumpAndSettle();
    expect(find.text('battery page'), findsOneWidget);
  });
}
