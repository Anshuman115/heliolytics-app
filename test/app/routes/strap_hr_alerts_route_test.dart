// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/strap/af_monitoring/af_monitoring_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/hr_alerts/strap_hr_alerts_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/strap/views/strap_view.dart';
import 'package:heliolytics/app/modules/strap_hr_alerts/bindings/strap_hr_alerts_binding.dart';
import 'package:heliolytics/app/modules/strap_hr_alerts/views/strap_hr_alerts_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/strap/strap_test_support.dart';
import '../modules/strap_hr_alerts/strap_hr_alerts_test_support.dart';

void main() {
  tearDown(resetGetx);

  test('Heart-rate alerts is named and carries its binding', () {
    expect(Routes.strapHrAlerts, '/strap/hr-alerts');
    expect(
      AppPages.pages.firstWhere((p) => p.name == Routes.strapHrAlerts).binding,
      isA<StrapHrAlertsBinding>(),
    );
  });

  testWidgets('the route opens Heart-rate alerts over the binding services', (
    tester,
  ) async {
    final fixture = HrAlertsFixture();
    Get.put<StrapHrAlertsService>(fixture.hrAlerts, permanent: true);
    Get.put<BandSessionService>(fixture.band, permanent: true);
    Get.put<SyncOrchestratorService>(fixture.sync, permanent: true);
    Get.put<AfMonitoringService>(fixture.afMonitoring, permanent: true);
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
            name: Routes.strapHrAlerts,
            page: AppPages.pages
                .firstWhere((p) => p.name == Routes.strapHrAlerts)
                .page,
            binding: StrapHrAlertsBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    Get.toNamed<void>(Routes.strapHrAlerts);
    await tester.pumpAndSettle();
    expect(find.byType(StrapHrAlertsView), findsOneWidget);
    expect(find.text('Heart-rate alerts'), findsOneWidget);
    expect(find.text('buzz outside band'), findsOneWidget);
  });

  testWidgets('the HR alerts entry on the Strap page opens it', (tester) async {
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
            name: Routes.strapHrAlerts,
            page: () => const Text('hr alerts page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('HR alerts'));
    await tester.tap(find.text('HR alerts'));
    await tester.pumpAndSettle();
    expect(find.text('hr alerts page'), findsOneWidget);
  });
}
