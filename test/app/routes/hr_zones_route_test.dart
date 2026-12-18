// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/app/modules/hr_zones/bindings/hr_zones_binding.dart';
import 'package:heliolytics/app/modules/hr_zones/views/hr_zones_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/hr_zones/hr_zones_test_support.dart';

void main() {
  tearDown(resetGetx);

  test('the Heart zones route is registered as a full page', () {
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.hrZones,
    );

    expect(page.opaque, isTrue);
    expect(Routes.hrZones, '/workouts/hr-zones');
  });

  testWidgets('the route opens Heart zones over the provider', (tester) async {
    final screen = HrZonesScreen();
    Get.put<HrZonesService>(screen.service, permanent: true);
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
            name: Routes.hrZones,
            page: AppPages.pages
                .firstWhere((page) => page.name == Routes.hrZones)
                .page,
            binding: HrZonesBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    Get.toNamed<void>(Routes.hrZones);
    await tester.pumpAndSettle();

    expect(find.byType(HrZonesView), findsOneWidget);
    expect(find.text('Heart zones'), findsOneWidget);
    expect(find.text('MAX HEART RATE'), findsOneWidget);
  });
}
