// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/storage/wake_buzz_storage.dart';
import 'package:heliolytics/app/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/strap/views/strap_view.dart';
import 'package:heliolytics/app/modules/strap_alarms/bindings/strap_alarms_binding.dart';
import 'package:heliolytics/app/modules/strap_alarms/views/strap_alarms_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/strap/strap_test_support.dart';
import '../modules/strap_alarms/strap_alarms_test_support.dart';

void main() {
  tearDown(resetGetx);

  test('Alarms is named and carries its binding', () {
    expect(Routes.strapAlarms, '/strap/alarms');
    expect(
      AppPages.pages.firstWhere((p) => p.name == Routes.strapAlarms).binding,
      isA<StrapAlarmsBinding>(),
    );
  });

  testWidgets('the route opens Alarms over the binding services', (
    tester,
  ) async {
    final fixture = AlarmsFixture();
    Get.put<SleepService>(fixture.sleep, permanent: true);
    Get.put<WakeBuzzStorage>(fixture.settings, permanent: true);
    Get.put<StrapAlarmService>(fixture.alarms, permanent: true);
    Get.put<BandSessionService>(fixture.band, permanent: true);
    Get.put<SyncOrchestratorService>(fixture.sync, permanent: true);
    await fixture.seedWake();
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
            name: Routes.strapAlarms,
            page: AppPages.pages
                .firstWhere((p) => p.name == Routes.strapAlarms)
                .page,
            binding: StrapAlarmsBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    Get.toNamed<void>(Routes.strapAlarms);
    await tester.pumpAndSettle();
    expect(find.byType(StrapAlarmsView), findsOneWidget);
    expect(find.text('Alarms'), findsOneWidget);
    expect(find.text('quiet wake-up'), findsOneWidget);
  });

  testWidgets('the Alarms entry on the Strap page opens it', (tester) async {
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
            name: Routes.strapAlarms,
            page: () => const Text('alarms page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Alarms'));
    await tester.tap(find.text('Alarms'));
    await tester.pumpAndSettle();
    expect(find.text('alarms page'), findsOneWidget);
  });
}
