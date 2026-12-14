// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/vibration/find_device_service.dart';
import 'package:heliolytics/app/data/services/strap/wear/strap_wear_contact_service.dart';
import 'package:heliolytics/app/data/services/strap/wear/wear_segments_service.dart';
import 'package:heliolytics/app/modules/strap/views/strap_view.dart';
import 'package:heliolytics/app/modules/strap_wear/bindings/strap_wear_binding.dart';
import 'package:heliolytics/app/modules/strap_wear/views/strap_wear_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/strap/strap_test_support.dart';
import '../modules/strap_wear/strap_wear_test_support.dart';

void main() {
  tearDown(resetGetx);

  test('Wear is named and carries its binding', () {
    expect(Routes.strapWear, '/strap/wear');
    expect(
      AppPages.pages.firstWhere((p) => p.name == Routes.strapWear).binding,
      isA<StrapWearBinding>(),
    );
  });

  testWidgets('the route opens Wear over the binding services', (tester) async {
    final fixture = StrapWearFixture();
    Get.put<BandSessionService>(fixture.band, permanent: true);
    Get.put<WearSegmentsService>(fixture.wearService, permanent: true);
    Get.put<AuthKeyStorage>(fixture.auth, permanent: true);
    Get.put<ConnectivityState>(fixture.connectivity, permanent: true);
    Get.put<StrapWearContactService>(fixture.contactService, permanent: true);
    Get.put<NotificationPermission>(fixture.permission, permanent: true);
    Get.put<FindDeviceService>(fixture.findService, permanent: true);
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
            name: Routes.strapWear,
            page: AppPages.pages
                .firstWhere((p) => p.name == Routes.strapWear)
                .page,
            binding: StrapWearBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    Get.toNamed<void>(Routes.strapWear);
    await tester.pumpAndSettle();
    expect(find.byType(StrapWearView), findsOneWidget);
    expect(find.text('On wrist'), findsOneWidget);
  });

  testWidgets('the Wear entry on the Strap page opens it', (tester) async {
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
            name: Routes.strapWear,
            page: () => const Text('wear page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Wear'));
    await tester.tap(find.text('Wear'));
    await tester.pumpAndSettle();
    expect(find.text('wear page'), findsOneWidget);
  });
}
