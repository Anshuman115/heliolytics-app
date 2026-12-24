// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/services/app/app_version_service.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/modules/data_dump/bindings/data_dump_binding.dart';
import 'package:heliolytics/modules/data_dump/controllers/data_dump_controller.dart';
import 'package:heliolytics/routes/app_pages.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../support/getx_test_helpers.dart';
import '../modules/setup/support/setup_test_services.dart';

class _MockBandAlerts extends Mock
    with _ServiceLifecycle
    implements BandAlertsService {}

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

void main() {
  tearDown(resetGetx);

  Future<DataDumpController> open(
    WidgetTester tester, {
    Object? arguments,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    Get.put<BandSessionService>(MockBandSessionService());
    Get.put<BandAlertsService>(_MockBandAlerts());
    Get.put(AppVersionService());
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          // The page and binding as the app declares them, without the setup
          // gate that needs the Riverpod-backed setup state.
          GetPage<void>(
            name: Routes.dataDump,
            page: AppPages.pages
                .firstWhere((p) => p.name == Routes.dataDump)
                .page,
            binding: DataDumpBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    Get.toNamed<void>(Routes.dataDump, arguments: arguments);
    await tester.pumpAndSettle();
    return Get.find<DataDumpController>();
  }

  testWidgets('opened from First sync the page is the setup step', (
    tester,
  ) async {
    final controller = await open(tester, arguments: DataDumpOrigin.setup);

    expect(controller.fromSetup, isTrue);
    expect(find.text('STEP 7 OF 7'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
  });

  testWidgets(
    'opened from Settings, or with no argument, it is the back bar page',
    (tester) async {
      final controller = await open(tester);

      expect(controller.fromSetup, isFalse);
      expect(find.text('STEP 7 OF 7'), findsNothing);
      expect(find.text('Skip'), findsNothing);
      expect(find.text('Data dump'), findsOneWidget);
    },
  );
}
