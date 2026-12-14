// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/off_body/strap_off_body_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/strap/views/strap_view.dart';
import 'package:heliolytics/app/modules/strap_off_body/bindings/strap_off_body_binding.dart';
import 'package:heliolytics/app/modules/strap_off_body/views/strap_off_body_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/strap/strap_test_support.dart';
import '../modules/strap_off_body/strap_off_body_test_support.dart';

void main() {
  tearDown(resetGetx);

  test('Off-body reminder is named and carries its binding', () {
    expect(Routes.strapOffBody, '/strap/off-body');
    expect(
      AppPages.pages.firstWhere((p) => p.name == Routes.strapOffBody).binding,
      isA<StrapOffBodyBinding>(),
    );
  });

  testWidgets('the route opens Off-body reminder over the binding services', (
    tester,
  ) async {
    final fixture = OffBodyFixture();
    Get.put<StrapOffBodyService>(fixture.offBody, permanent: true);
    Get.put<NotificationPermission>(fixture.notifications, permanent: true);
    Get.put<BandSessionService>(fixture.band, permanent: true);
    Get.put<SyncOrchestratorService>(fixture.sync, permanent: true);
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
            name: Routes.strapOffBody,
            page: AppPages.pages
                .firstWhere((p) => p.name == Routes.strapOffBody)
                .page,
            binding: StrapOffBodyBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    Get.toNamed<void>(Routes.strapOffBody);
    await tester.pumpAndSettle();
    expect(find.byType(StrapOffBodyView), findsOneWidget);
    expect(find.text('Off-body reminder'), findsOneWidget);
    expect(find.text('HOW IT HAPPENS'), findsOneWidget);
  });

  testWidgets('the Off-body entry on the Strap page opens it', (tester) async {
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
            name: Routes.strapOffBody,
            page: () => const Text('off-body page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Off-body'));
    await tester.tap(find.text('Off-body'));
    await tester.pumpAndSettle();
    expect(find.text('off-body page'), findsOneWidget);
  });
}
